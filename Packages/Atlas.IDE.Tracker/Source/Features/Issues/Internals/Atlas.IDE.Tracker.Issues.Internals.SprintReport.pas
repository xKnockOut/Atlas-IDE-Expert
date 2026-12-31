/// <summary>Burndown der Sprint-Kachel aus dem Bericht des Trackers, ohne VCL und Open Tools API.</summary>
/// <remarks>
/// Legt den Bericht des Trackers (TAtlasSprintReport, ein Wert je Kalendertag) auf die Arbeitstage der Kachel
/// (TAtlasSprintView) und ersetzt damit Ist- und Ideallinie. Passt er nicht zum Sprint, bleibt die eigene Rechnung.
/// - Ein überholter Bericht wird benutzt, nicht verworfen: Der Tracker rechnet ihn erst neu, wenn jemand das Diagramm
///   öffnet, sonst gäbe es fast nie einen. Sein letzter Tag ist womöglich mitten am Tag gerechnet und zählt nicht; die
///   Tage danach kommen aus der eigenen Rechnung, die die heutigen Karten kennt.
/// - Bericht und eigene Rechnung werden nur verbunden, wenn sie an der Nahtstelle zusammenpassen. Das Board kann den
///   Bericht in einer anderen Einheit oder über andere Karten führen; eine geklebte Linie wäre dann falsch.
/// - Zwischenspeicher als JSON neben dem Stand des Boards.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.SprintReport;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.Sprint,
  Atlas.IDE.Tracker.Issues.Contract.SprintReport;

type
  /// <summary>Kurve der Kachel aus dem Bericht des Trackers.</summary>
  TAtlasSprintReportCurve = class
  public const
    /// <summary>Fassung des Zwischenspeichers.</summary>
    cVersion = 1;
    /// <summary>So viele Tage darf der erste Wert vom Sprintbeginn abweichen (Wochenende, Zeitzone).</summary>
    cMaxStartGap = 3;
    /// <summary>Anschluss an die eigene Rechnung: kleinerer durch größeren Wert, mindestens.</summary>
    cMinJoinRatio = 0.5;
  public
    /// <summary>Ist- und Ideallinie von AView durch den Bericht AReport ersetzen. False, AView unverändert, wenn er
    /// nicht passt.</summary>
    class function Apply(var AView: TAtlasSprintView; const AReport: TAtlasSprintReport): Boolean; static;
    /// <summary>Rest am Ende des Arbeitstags ADay (0 = Beginn) laut AReport; 0 ohne Werte. Einzige Stelle, an der ein
    /// Berichtstag einem Sprinttag zugeordnet wird: Der Wert gilt als Stand am Ende seines Tages. Werte vom Wochenende
    /// fallen damit auf den nächsten Arbeitstag.</summary>
    class function ValueAt(const AView: TAtlasSprintView; const AReport: TAtlasSprintReport; ADay: Integer): Double;
      static;
    /// <summary>AReport als JSON-Text für den Zwischenspeicher.</summary>
    class function ToJson(const AReport: TAtlasSprintReport): string; static;
    /// <summary>Umkehrung von ToJson; False (AReport leer) bei ungültigem JSON, anderer Fassung oder unlesbarem Tag.
    /// </summary>
    class function FromJson(const AJson: string; out AReport: TAtlasSprintReport): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.JSON,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Text.Json,
  Atlas.IDE.Tracker.Issues.Internals.Sprint;

/// <summary>So viele Arbeitstage von AView, höchstens bis heute, enden spätestens am Tag ADay.</summary>
function DaysUntil(const AView: TAtlasSprintView; ADay: Integer): Integer;
begin
  Result := 0;
  while (Result < AView.Today) and (Trunc(AView.Dates[Result]) <= ADay) do
  begin
    Inc(Result);
  end;
end;

/// <summary>Passen zwei Werte desselben Tages aus verschiedener Rechnung so weit zusammen, dass eine Linie von einem
/// zum anderen wechseln darf?</summary>
function Joins(ALeft, ARight: Double): Boolean;
begin
  Result := Min(ALeft, ARight) >= TAtlasSprintReportCurve.cMinJoinRatio * Max(ALeft, ARight);
end;

/// <summary>Ausgangswert der Ideallinie: der erste Wert von AActual über 0. Nicht jedes Team füllt den Sprint schon am
/// ersten Tag. 0, wenn keiner darüber liegt.</summary>
function StartOf(const AActual: TArray<Double>): Double;
var
  mValue: Double;
begin
  Result := 0;
  for mValue in AActual do
  begin
    if mValue > 0 then
    begin
      Exit(mValue);
    end;
  end;
end;

/// <summary>AValues in einer neuen Liste, jeder Wert mal AFactor.</summary>
function Multiplied(const AValues: TArray<Double>; AFactor: Double): TArray<Double>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AValues));
  for mIndex := 0 to High(AValues) do
  begin
    Result[mIndex] := AValues[mIndex] * AFactor;
  end;
end;

/// <summary>Ein Tag aus dem Zwischenspeicher, [Tag, Wert]; False bei anderem Aufbau.</summary>
function ReadPair(AItem: TJSONValue; out APoint: TAtlasSprintReportPoint): Boolean;
var
  mPair: TJSONArray;
begin
  APoint := Default(TAtlasSprintReportPoint);
  Result := (AItem is TJSONArray) and (TJSONArray(AItem).Count = 2);
  if not Result then
  begin
    Exit;
  end;
  mPair := TJSONArray(AItem);
  Result := (mPair.Items[0] is TJSONNumber) and (mPair.Items[1] is TJSONNumber) and
    TryStrToInt(mPair.Items[0].Value, APoint.Day);
  if Result then
  begin
    APoint.Value := TJSONNumber(mPair.Items[1]).AsDouble;
  end;
end;

{ TAtlasSprintReportCurve }

class function TAtlasSprintReportCurve.Apply(var AView: TAtlasSprintView; const AReport: TAtlasSprintReport): Boolean;
var
  mUsable, mReach, mDay: Integer;
  mActual: TArray<Double>;
  mStart: Double;
begin
  mUsable := Length(AReport.Points);
  if AReport.Outdated then
  begin
    Dec(mUsable);
  end;
  Result := AView.Known and (AView.DayCount > 0) and (mUsable > 0) and
    (Abs(AReport.Points[0].Day - Trunc(AView.Start)) <= cMaxStartGap);
  if not Result then
  begin
    Exit;
  end;
  // Ein frischer Bericht gilt bis heute, auch wenn er früher endet: Danach hat sich nichts geändert.
  mReach := AView.Today;
  if AReport.Outdated then
  begin
    mReach := DaysUntil(AView, AReport.Points[mUsable - 1].Day);
  end;
  Result := (mReach = AView.Today) or ((AView.UsesPoints or not AReport.Hours) and
    Joins(ValueAt(AView, AReport, mReach), AView.Actual[mReach]));
  if not Result then
  begin
    Exit;
  end;
  // Neue Listen: Andere Kopien der Ansicht teilen sich die alten.
  mActual := Copy(AView.Actual);
  for mDay := 0 to mReach do
  begin
    mActual[mDay] := ValueAt(AView, AReport, mDay);
  end;
  // Nie etwas zu tun: Dem Bericht fehlen die Schätzungen oder seine Abfrage trifft keine Karte.
  mStart := StartOf(mActual);
  Result := mStart > 0;
  if not Result then
  begin
    Exit;
  end;
  AView.Actual := mActual;
  AView.Ideal := TAtlasTrackerSprint.Ideal(mStart, AView.DayCount);
  if AView.HasPrevious and (AView.Total > 0) then
  begin
    AView.Previous := Multiplied(AView.Previous, mStart / AView.Total);
  end;
  AView.FromReport := True;
end;

class function TAtlasSprintReportCurve.ValueAt(const AView: TAtlasSprintView; const AReport: TAtlasSprintReport;
  ADay: Integer): Double;
var
  mPoint: TAtlasSprintReportPoint;
begin
  Result := 0;
  if Length(AReport.Points) = 0 then
  begin
    Exit;
  end;
  Result := AReport.Points[0].Value;
  if (ADay <= 0) or (ADay > Length(AView.Dates)) then
  begin
    Exit;
  end;
  for mPoint in AReport.Points do
  begin
    if mPoint.Day <= Trunc(AView.Dates[ADay - 1]) then
    begin
      Result := mPoint.Value;
    end;
  end;
end;

class function TAtlasSprintReportCurve.ToJson(const AReport: TAtlasSprintReport): string;
var
  mRoot: TJSONObject;
  mList, mPair: TJSONArray;
  mPoint: TAtlasSprintReportPoint;
begin
  mRoot := TJSONObject.Create;
  mRoot.AddPair('version', TJSONNumber.Create(cVersion));
  mRoot.AddPair('board', AReport.BoardId);
  mRoot.AddPair('sprint', AReport.SprintId);
  mRoot.AddPair('hours', TJSONBool.Create(AReport.Hours));
  mRoot.AddPair('outdated', TJSONBool.Create(AReport.Outdated));
  mList := TJSONArray.Create;
  mRoot.AddPair('points', mList);
  for mPoint in AReport.Points do
  begin
    mPair := TJSONArray.Create;
    mPair.AddElement(TJSONNumber.Create(mPoint.Day));
    mPair.AddElement(TJSONNumber.Create(mPoint.Value));
    mList.AddElement(mPair);
  end;
  Result := TJsonBuild.TextAndFree(mRoot);
end;

class function TAtlasSprintReportCurve.FromJson(const AJson: string; out AReport: TAtlasSprintReport): Boolean;
var
  mRoot: TJSONObject;
  mItems: TJSONArray;
  mReport: TAtlasSprintReport;
  mIndex: Integer;
begin
  AReport := Default(TAtlasSprintReport);
  mReport := Default(TAtlasSprintReport);
  mRoot := TJsonRead.ParseObject(AJson);
  try
    mItems := TJsonRead.Items(mRoot, 'points');
    Result := (TJsonRead.Int(mRoot, 'version') = cVersion) and (mItems <> nil);
    if not Result then
    begin
      Exit;
    end;
    mReport.BoardId := TJsonRead.Text(mRoot, 'board');
    mReport.SprintId := TJsonRead.Text(mRoot, 'sprint');
    mReport.Hours := TJsonRead.Flag(mRoot, 'hours');
    mReport.Outdated := TJsonRead.Flag(mRoot, 'outdated');
    SetLength(mReport.Points, mItems.Count);
    for mIndex := 0 to High(mReport.Points) do
    begin
      Result := Result and ReadPair(mItems.Items[mIndex], mReport.Points[mIndex]);
    end;
    if Result then
    begin
      AReport := mReport;
    end;
  finally
    mRoot.Free;
  end;
end;

end.
