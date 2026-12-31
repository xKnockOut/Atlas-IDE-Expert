/// <summary>Sprint-Bericht von YouTrack lesen: Adressen, Antworten und der Abruf in zwei Schritten.</summary>
/// <remarks>
/// YouTrack führt zu jedem Sprint höchstens einen Bericht. Atlas liest ihn in zwei Schritten:
/// - GET &lt;url&gt;/api/agiles/&lt;Board&gt;/sprints/&lt;Sprint&gt;?fields=id,report(id,$type): Kennung und Art.
///   Ob es der Burndown oder das Cumulative Flow Diagram ist, stellt das Board ein.
/// - GET &lt;url&gt;/api/reports/&lt;Kennung&gt;?fields=…: Rest je Kalendertag (remainingEstimation), Einheit
///   (yaxisType) und Zustand (status).
/// Die Schnittstelle ist nicht dokumentiert und nicht zugesichert; JetBrains nutzt sie in den eigenen Widgets. Darum
/// fragt Atlas sie getrennt vom Board (ein Server, der das Feld ablehnt, stört das Board nicht), liest streng und gibt
/// bei allem Unerwarteten keinen Bericht: Die Kachel rechnet dann selbst. Rechnet YouTrack noch oder antwortet es
/// nicht, ist das vorübergehend (Pending), alles andere endgültig (Missing).
/// Es geht nur GET hinaus. Der Bericht gehört zum Board und damit dem Team; anlegen oder neu rechnen lassen würde für
/// alle etwas ändern.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackReports;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Contract.SprintReport;

type
  /// <summary>Liest den Burndown-Bericht eines Sprints von YouTrack.</summary>
  TAtlasYouTrackReports = class
  public const
    /// <summary>Felder der ersten Anfrage: Bericht des Sprints.</summary>
    cReferenceFields = 'id,report(id,$type)';
    /// <summary>Felder der zweiten Anfrage: Werte und Zustand des Berichts.</summary>
    cReportFields = 'id,$type,data(remainingEstimation(time,value),yaxisType(id,name)),' +
      'status(calculationInProgress,error,errorMessage,isOutdated)';
    /// <summary>Mehr Tage hat kein Sprint; darüber gilt die Antwort als unlesbar.</summary>
    cMaxPoints = 1000;
  public
    /// <summary>Adresse des Berichts AReportId; '' ohne Server oder gültige Kennung.</summary>
    class function ReportUrl(const ATarget: TAtlasTrackerTarget; const AReportId: string): string; static;
    /// <summary>Kennung des Burndown-Berichts aus der Antwort zum Sprint; False ohne Bericht oder bei anderer Art.
    /// </summary>
    class function ParseReference(const AJson: string; out AReportId: string): Boolean; static;
    /// <summary>Antwort von /api/reports/&lt;id&gt;; AReport ist leer, wenn sie kein fertiger, lesbarer Burndown ist.
    /// Pending, wenn YouTrack ihn gerade oder noch nicht gerechnet hat. Board und Sprint setzt Load.</summary>
    class function ParseBurndown(const AJson: string; out AReport: TAtlasSprintReport): TAtlasSprintReportAnswer;
      static;
    /// <summary>Siehe IAtlasTrackerSprintReports.SprintReport.</summary>
    class function Load(const ARequest: TAtlasBoardRequest;
      out AReport: TAtlasSprintReport): TAtlasSprintReportAnswer; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.JSON,
  System.Diagnostics,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Text.Json,
  Atlas.Text.Timestamps,
  Atlas.Text.Uris,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackApi,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackBoards,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackJson;

const
  /// <summary>Ende der Art eines Burndown-Berichts; davor steht seine Bindung, bei älteren Servern auch ein Paket.
  /// </summary>
  cBurndownType = 'BurndownReport';
  /// <summary>Name der Einheit „Zeitraum“: Werte in Minuten.</summary>
  cPeriod = 'period';
  cMinutesPerHour = 60;

/// <summary>Ist AReport der Art nach ein Burndown? Ohne Angabe ja, dann entscheidet der Inhalt.</summary>
function IsBurndown(AReport: TJSONObject): Boolean;
var
  mType: string;
begin
  mType := TJsonRead.Text(AReport, '$type');
  Result := (mType = '') or EndsText(cBurndownType, mType);
end;

/// <summary>Ist die Berechnung nach dem Zustand AStatus (nil = unbekannt) gescheitert?</summary>
function HasFailed(AStatus: TJSONObject): Boolean;
begin
  Result := TJsonRead.Flag(AStatus, 'error') or (TJsonRead.TrimmedText(AStatus, 'errorMessage') <> '');
end;

/// <summary>Fehlen dem Bericht ARoot nur die fertigen Werte? YouTrack rechnet dann gerade oder wartet damit, bis
/// jemand das Diagramm öffnet (data ist null).</summary>
function IsCalculating(ARoot, AStatus: TJSONObject): Boolean;
begin
  Result := TJsonRead.Flag(AStatus, 'calculationInProgress') or (TJsonRead.Value(ARoot, 'data') is TJSONNull);
end;

/// <summary>Was eine Anfrage ohne Antwort 200 bedeutet: Ohne Verbindung, Zeit oder bei einem Fehler des Servers kann
/// die nächste gelingen; ein Nein (kein Recht, kein Bericht, unbekanntes Feld) bleibt eins.</summary>
function AnswerOf(AError: TAtlasCiFetchError): TAtlasSprintReportAnswer;
begin
  case AError of
    TAtlasCiFetchError.Network, TAtlasCiFetchError.Timeout, TAtlasCiFetchError.Server, TAtlasCiFetchError.Cancelled:
      Result := TAtlasSprintReportAnswer.Pending;
  else
    Result := TAtlasSprintReportAnswer.Missing;
  end;
end;

/// <summary>Ein Tag aus remainingEstimation; False ohne Datum oder nicht negative Zahl.</summary>
function ReadPoint(AItem: TJSONObject; AHours: Boolean; out APoint: TAtlasSprintReportPoint): Boolean;
var
  mDate: TDateTime;
  mValue: TJSONValue;
begin
  APoint := Default(TAtlasSprintReportPoint);
  mValue := TJsonRead.Value(AItem, 'value');
  Result := TTextTimestamp.TryParseDate(TJsonRead.StrictText(AItem, 'time'), mDate) and (mValue is TJSONNumber);
  if not Result then
  begin
    Exit;
  end;
  APoint.Day := Trunc(mDate);
  APoint.Value := TJSONNumber(mValue).AsDouble;
  if AHours then
  begin
    APoint.Value := APoint.Value / cMinutesPerHour;
  end;
  Result := APoint.Value >= 0;
end;

/// <summary>Alle Tage aus AItems, bei gleichem Tag der spätere Wert. False, wenn einer unlesbar ist, die Tage nicht
/// aufsteigen oder ihre Zahl nicht stimmen kann: Lücken zu raten hieße, eine falsche Linie zu zeichnen.</summary>
function ReadPoints(AItems: TJSONArray; AHours: Boolean; out APoints: TArray<TAtlasSprintReportPoint>): Boolean;
var
  mItem: TJSONValue;
  mPoint: TAtlasSprintReportPoint;
  mCount: Integer;
begin
  APoints := nil;
  Result := (AItems <> nil) and (AItems.Count > 0) and (AItems.Count <= TAtlasYouTrackReports.cMaxPoints);
  if not Result then
  begin
    Exit;
  end;
  SetLength(APoints, AItems.Count);
  mCount := 0;
  for mItem in AItems do
  begin
    Result := ReadPoint(TJsonRead.AsObject(mItem), AHours, mPoint) and
      ((mCount = 0) or (mPoint.Day >= APoints[mCount - 1].Day));
    if not Result then
    begin
      Exit;
    end;
    if (mCount = 0) or (mPoint.Day > APoints[mCount - 1].Day) then
    begin
      Inc(mCount);
    end;
    APoints[mCount - 1] := mPoint;
  end;
  SetLength(APoints, mCount);
end;

{ TAtlasYouTrackReports }

class function TAtlasYouTrackReports.ReportUrl(const ATarget: TAtlasTrackerTarget; const AReportId: string): string;
begin
  Result := '';
  if (ATarget.Server <> '') and TAtlasYouTrackJson.ValidId(AReportId) then
  begin
    Result := ATarget.Url + '/api/reports/' + AReportId + '?fields=' + TTextUris.PercentEncode(cReportFields);
  end;
end;

class function TAtlasYouTrackReports.ParseReference(const AJson: string; out AReportId: string): Boolean;
var
  mSprint, mReport: TJSONObject;
  mId: string;
begin
  AReportId := '';
  mSprint := TJsonRead.ParseObject(AJson);
  try
    mReport := TJsonRead.Obj(mSprint, 'report');
    mId := TJsonRead.Text(mReport, 'id');
    Result := TAtlasYouTrackJson.ValidId(mId) and IsBurndown(mReport);
    if Result then
    begin
      AReportId := mId;
    end;
  finally
    mSprint.Free;
  end;
end;

class function TAtlasYouTrackReports.ParseBurndown(const AJson: string;
  out AReport: TAtlasSprintReport): TAtlasSprintReportAnswer;
var
  mRoot, mData, mStatus: TJSONObject;
  mReport: TAtlasSprintReport;
begin
  AReport := Default(TAtlasSprintReport);
  mReport := Default(TAtlasSprintReport);
  Result := TAtlasSprintReportAnswer.Missing;
  mRoot := TJsonRead.ParseObject(AJson);
  try
    mData := TJsonRead.Obj(mRoot, 'data');
    mStatus := TJsonRead.Obj(mRoot, 'status');
    mReport.Hours := SameText(TJsonRead.TrimmedText(TJsonRead.Obj(mData, 'yaxisType'), 'name'), cPeriod);
    // Unbekannt heißt überholt: dann zählt der letzte Tag nicht.
    mReport.Outdated := TJsonRead.FlagOr(mStatus, 'isOutdated', True);
    if not IsBurndown(mRoot) or HasFailed(mStatus) then
    begin
      Exit;
    end;
    if IsCalculating(mRoot, mStatus) then
    begin
      Result := TAtlasSprintReportAnswer.Pending;
    end
    else if ReadPoints(TJsonRead.Items(mData, 'remainingEstimation'), mReport.Hours, mReport.Points) then
    begin
      AReport := mReport;
      Result := TAtlasSprintReportAnswer.Ready;
    end;
  finally
    mRoot.Free;
  end;
end;

class function TAtlasYouTrackReports.Load(const ARequest: TAtlasBoardRequest;
  out AReport: TAtlasSprintReport): TAtlasSprintReportAnswer;
var
  mWatch: TStopwatch;
  mText, mReportId: string;
  mError: TAtlasCiFetchError;
begin
  AReport := Default(TAtlasSprintReport);
  mWatch := TStopwatch.StartNew;
  mError := TAtlasCiFetchError.None;
  // Ohne Sprint nicht nach dem aktuellen fragen: Der Bericht muss zu dem gehören, den die Kachel zeigt.
  if (ARequest.Transport <> nil) and (Trim(ARequest.SprintId) <> '') and
    TAtlasYouTrackApi.GetText(ARequest.Transport, TAtlasYouTrackBoards.SprintUrl(ARequest.Target, ARequest.BoardId,
    ARequest.SprintId, cReferenceFields), ARequest.TimeoutMs, mText, mError) and
    ParseReference(mText, mReportId) and
    TAtlasYouTrackApi.GetText(ARequest.Transport, ReportUrl(ARequest.Target, mReportId),
    TAtlasYouTrackApi.Rest(mWatch, ARequest.TimeoutMs), mText, mError) then
  begin
    Result := ParseBurndown(mText, AReport);
  end
  else
  begin
    Result := AnswerOf(mError);
  end;
  if Result = TAtlasSprintReportAnswer.Ready then
  begin
    AReport.BoardId := ARequest.BoardId;
    AReport.SprintId := ARequest.SprintId;
  end;
end;

end.
