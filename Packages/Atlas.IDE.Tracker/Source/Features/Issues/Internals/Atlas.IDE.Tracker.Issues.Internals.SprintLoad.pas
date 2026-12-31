/// <summary>Abfrage des Bereichs „Sprint“, ohne IDE prüfbar: Lauf im Hintergrund und Zeitpunkt der nächsten
/// Abfrage.</summary>
/// <remarks>
/// Abfrage des Bereichs „Sprint“ (#1277) ohne IDE prüfbar (#1967); die IDE
/// (Atlas.IDE.Tracker.Issues.Internals.SprintTile) ruft
/// nur noch Hintergrundarbeiter, Willkommensseite und Einstellungen:
/// - Eine Abfrage im Hintergrund: aktueller Sprint (gewähltes Board, ist es weg: das erste des Projekts),
///   Arbeitstage, auf Wunsch der Bericht des Trackers zum Sprint (#2441) und mit Vergleich die Vorsprints,
///   abgeschlossene nur einmal (Zwischenspeicher), höchstens so lange, wie Zeit übrig ist.
/// - Stand der Kachel je Tracker: aus dem Zwischenspeicher, nach Antwort bzw. Fehler.
/// - Der Bericht ist eine Zugabe: Fehlt er oder bricht er ab, bleibt der Sprint. Rechnet der Tracker gerade oder
///   antwortet er nicht, gilt der letzte passende weiter, als überholt; so springt die Kurve nicht. Gibt es keinen
///   lesbaren mehr (anderes Diagramm, kein Recht), fällt auch der letzte weg.
/// - Wann neu geladen wird.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.SprintLoad;

interface

uses
  System.Diagnostics,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.Sprint,
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Contract.SprintReport,
  Atlas.IDE.Tracker.Issues.Contract.Sprint,
  Atlas.IDE.Tracker.Issues.Contract.Files;

type
  /// <summary>Ergebnis einer Abfrage im Hintergrund.</summary>
  TAtlasSprintResult = record
    Succeeded: Boolean;
    Snapshot: TAtlasBoardSnapshot;
    Calendar: TAtlasSprintCalendar;
    /// <summary>Arbeitstage kamen vom Tracker (sonst bleibt der Kalender des Stands).</summary>
    CalendarKnown: Boolean;
    Previous: TArray<TAtlasSprintSummary>;
    WithPrevious: Boolean;
    /// <summary>Bericht des Trackers zum Sprint; leer ohne.</summary>
    Report: TAtlasSprintReport;
    /// <summary>Nach dem Bericht wurde gefragt. Sagt nichts darüber, ob es einen gibt: Sonst fragte die Kachel einen
    /// Tracker ohne Berichte immer wieder.</summary>
    WithReport: Boolean;
    /// <summary>Der Bericht ist nur gerade nicht zu haben: Der letzte passende gilt weiter.</summary>
    ReportPending: Boolean;
    Error: TAtlasCiFetchError;
    /// <summary>Abgebrochen mit einer Ausnahme dieser Klasse (für das Protokoll); '' sonst. Mit Succeeded betraf sie
    /// nur den Bericht.</summary>
    Aborted: string;
    /// <summary>Fehlschlag mit AError; ACalendar bleibt.</summary>
    class function Failed(const ACalendar: TAtlasSprintCalendar; AError: TAtlasCiFetchError): TAtlasSprintResult;
      static;
  end;

  /// <summary>Stand der Kachel für den Tracker des Projekts (letzte Antwort bzw. Zwischenspeicher).</summary>
  TAtlasSprintState = record
    HasSnapshot: Boolean;
    Snapshot: TAtlasBoardSnapshot;
    Calendar: TAtlasSprintCalendar;
    Previous: TArray<TAtlasSprintSummary>;
    // Die Vorsprints wurden mit dem Vergleich geladen (issues.sprint.compare eingeschaltet: neu laden).
    WithPrevious: Boolean;
    /// <summary>Letzter Bericht des Trackers; ob er zum Sprint passt, sagt Fits.</summary>
    Report: TAtlasSprintReport;
    /// <summary>Bei der letzten Abfrage wurde nach dem Bericht gefragt.</summary>
    WithReport: Boolean;
    Stale: Boolean;
    Error: TAtlasCiFetchError;
    /// <summary>Neuer Tracker ATarget: Stand und Arbeitstage aus dem Zwischenspeicher in AFolder (ACacheName,
    /// AWorkDaysName), Vorsprints und Bericht nur von dort; fehlt einer, holt ihn die nächste Abfrage.</summary>
    procedure Restore(const AFiles: IAtlasTrackerFiles; const AFolder: string; const ATarget: TAtlasTrackerTarget;
      const ACacheName,
      AWorkDaysName: string);
    /// <summary>Antwort ohne Erfolg: letzter Stand bleibt mit Grund AError.</summary>
    procedure Fail(AError: TAtlasCiFetchError);
    /// <summary>Antwort AResult übernehmen, abgerufen ANow (UTC); Kalender nur, wenn der Tracker ihn kennt.</summary>
    procedure Take(const AResult: TAtlasSprintResult; ANow: TDateTime);
    /// <summary>Fehlt, was die Einstellungen verlangen? ACompare: Vorsprints, AReport: Bericht; jeweils gewünscht,
    /// aber bei der letzten Abfrage nicht mitgeladen.</summary>
    function Lacks(ACompare, AReport: Boolean): Boolean;
  end;

  /// <summary>Eine Abfrage: aktueller Sprint, Arbeitstage und mit Vergleich die Vorsprints; läuft im
  /// Hintergrund und schreibt nur in Outcome.</summary>
  TAtlasSprintJob = record
    Target: TAtlasTrackerTarget;
    Boards: IAtlasTrackerBoards;
    WorkDays: IAtlasTrackerWorkDays;
    /// <summary>Berichte des Anbieters; nil ohne.</summary>
    Reports: IAtlasTrackerSprintReports;
    Transport: IAtlasCiTransport;
    /// <summary>Dateizugriff für den Zwischenspeicher.</summary>
    Files: IAtlasTrackerFiles;
    Folder: string;
    /// <summary>Gewähltes Board ('' = das erste des Projekts).</summary>
    BoardId: string;
    /// <summary>issues.sprint.compare: frühere Sprints fragen.</summary>
    Compare: Boolean;
    /// <summary>issues.sprint.report: nach dem Bericht des Sprints fragen.</summary>
    WithReport: Boolean;
    Watch: TStopwatch;
    Outcome: TAtlasSprintResult;
    /// <summary>Abfrage ausführen: aktuellen Sprint, Arbeitstage und auf Wunsch Bericht und frühere Sprints laden.
    /// </summary>
    procedure Execute;
    /// <summary>Board des aktuellen Sprints laden.</summary>
    function LoadCurrent: Boolean;
    /// <summary>Arbeitstage des Trackers laden, wenn der Anbieter sie kennt.</summary>
    procedure LoadWorkDays;
    /// <summary>Bericht zum Sprint laden, wenn gewünscht und der Anbieter Berichte hat. Eine Ausnahme bleibt hier und
    /// lässt den Sprint unberührt.</summary>
    procedure LoadReport;
    /// <summary>Frühere Sprints für den Vergleich laden.</summary>
    procedure LoadPrevious;
  end;

  TAtlasSprintLoad = class
  public const
    /// <summary>Weniger Zeit übrig: keine weiteren Vorsprints fragen.</summary>
    cMinLeftMs = 1000;
    cMsPerMinute = 60000;
    /// <summary>Zeitgrenze für den Bericht, beide Anfragen zusammen.</summary>
    cReportTimeoutMs = 4000;
    /// <summary>Name des Zwischenspeichers für den Bericht. Kein Name eines Vorsprints (SummaryName): Dort folgen auf
    /// „sprint“ immer zwei Kennungen.</summary>
    cReportName = 'sprint-report';
  public
    /// <summary>Zusammenfassung des abgeschlossenen Sprints ASprintId aus dem Zwischenspeicher; False ohne
    /// (lesbare) Datei.</summary>
    class function CachedSummary(const AFiles: IAtlasTrackerFiles; const AFolder: string;
      const ATarget: TAtlasTrackerTarget;
      const ABoardId, ASprintId: string; out ASummary: TAtlasSprintSummary): Boolean; static;
    /// <summary>Zusammenfassung eines abgeschlossenen Sprints merken; Fehler beim Schreiben werden übergangen.
    /// </summary>
    class procedure SaveSummary(const AFiles: IAtlasTrackerFiles; const AFolder: string;
      const ATarget: TAtlasTrackerTarget; const ABoardId: string;
      const ASummary: TAtlasSprintSummary); static;
    /// <summary>Gemerkter Bericht des Trackers ATarget aus dem Zwischenspeicher; False ohne (lesbare) Datei.</summary>
    class function CachedReport(const AFiles: IAtlasTrackerFiles; const AFolder: string;
      const ATarget: TAtlasTrackerTarget;
      out AReport: TAtlasSprintReport): Boolean; static;
    /// <summary>Bericht als letzten von ATarget merken; ohne Werte gibt es keinen mehr. Fehler beim Schreiben und
    /// Löschen werden übergangen.</summary>
    class procedure SaveReport(const AFiles: IAtlasTrackerFiles; const AFolder: string;
      const ATarget: TAtlasTrackerTarget;
      const AReport: TAtlasSprintReport); static;
    /// <summary>Neu laden? Noch nie (ALoadedTick 0), nach ADueMinutes oder wenn dem Stand etwas fehlt (ALacks, siehe
    /// TAtlasSprintState.Lacks).</summary>
    class function Due(ALoadedTick, ANowMs: UInt64; ADueMinutes: Integer; ALacks: Boolean): Boolean; static;
    /// <summary>Aktuelle Zeit in UTC.</summary>
    class function NowUtc: TDateTime; static;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  System.Math,
  Atlas.IDE.Tracker.Issues.Internals.Board,
  Atlas.IDE.Tracker.Issues.Internals.SprintReport;

{ TAtlasSprintResult }

class function TAtlasSprintResult.Failed(const ACalendar: TAtlasSprintCalendar;
  AError: TAtlasCiFetchError): TAtlasSprintResult;
begin
  Result := Default(TAtlasSprintResult);
  Result.Calendar := ACalendar;
  Result.Error := AError;
end;

/// <summary>Lässt sich ein Bericht auf den Sprint ASprint legen? Dafür braucht er Kennung und Zeitraum.</summary>
function CanTakeReport(const ASprint: TAtlasBoardSprint): Boolean;
begin
  Result := (ASprint.Id <> '') and (ASprint.Start > 0) and (ASprint.Finish > ASprint.Start);
end;

{ TAtlasSprintJob }

procedure TAtlasSprintJob.Execute;
begin
  Watch := TStopwatch.StartNew;
  Outcome.WithPrevious := Compare;
  Outcome.WithReport := WithReport;
  try
    Outcome.Succeeded := LoadCurrent;
    if Outcome.Succeeded then
    begin
      LoadWorkDays;
      LoadReport;
    end;
    if Outcome.Succeeded and Compare then
    begin
      LoadPrevious;
    end;
  except
    // Kein Dialog, kein Fehler an die IDE: als Netzfehler werten; die IDE schreibt die Klasse ins Protokoll.
    on E: Exception do
    begin
      Outcome.Succeeded := False;
      Outcome.Error := TAtlasCiFetchError.Network;
      Outcome.Aborted := E.ClassName;
    end;
  end;
  Transport := nil;
end;

function TAtlasSprintJob.LoadCurrent: Boolean;
begin
  Result := Boards.LoadBoard(TAtlasBoardRequest.Create(Target, Transport, BoardId, '', TAtlasTrackerBoard.cTimeoutMs),
    Outcome.Snapshot, Outcome.Error);
  // Board weg (gelöscht, kein Zugriff mehr): das erste des Projekts.
  if not Result and (BoardId <> '') and (Outcome.Error = TAtlasCiFetchError.NotFound) then
  begin
    Result := Boards.LoadBoard(TAtlasBoardRequest.Create(Target, Transport, '', '', TAtlasTrackerBoard.cTimeoutMs),
      Outcome.Snapshot, Outcome.Error);
  end;
end;

procedure TAtlasSprintJob.LoadWorkDays;
var
  mDays: TArray<Integer>;
begin
  if (WorkDays <> nil) and WorkDays.WorkDays(Target, Transport, TAtlasTrackerBoard.cTimeoutMs, mDays) then
  begin
    Outcome.Calendar := TAtlasSprintCalendar.Create(mDays);
    Outcome.CalendarKnown := True;
  end;
end;

procedure TAtlasSprintJob.LoadReport;
var
  mLeft: Integer;
begin
  mLeft := Integer(Min(TAtlasSprintLoad.cReportTimeoutMs, TAtlasTrackerSprint.cTimeoutMs - Watch.ElapsedMilliseconds));
  if not WithReport or (Reports = nil) or not CanTakeReport(Outcome.Snapshot.Sprint) then
  begin
    Exit;
  end;
  // Ohne genug Zeit für die Frage gilt dasselbe wie ohne Antwort.
  Outcome.ReportPending := mLeft < TAtlasSprintLoad.cMinLeftMs;
  if Outcome.ReportPending then
  begin
    Exit;
  end;
  try
    Outcome.ReportPending := Reports.SprintReport(TAtlasBoardRequest.Create(Target, Transport,
      Outcome.Snapshot.Board.Id, Outcome.Snapshot.Sprint.Id, mLeft), Outcome.Report) =
      TAtlasSprintReportAnswer.Pending;
  except
    // Der Bericht ist nur eine Zugabe: Sprint und Zahlen gelten auch ohne ihn.
    on E: Exception do
    begin
      Outcome.Report := Default(TAtlasSprintReport);
      Outcome.Aborted := E.ClassName;
    end;
  end;
end;

procedure TAtlasSprintJob.LoadPrevious;
var
  mSprint: TAtlasBoardSprint;
  mSummary: TAtlasSprintSummary;
  mOld: TAtlasBoardSnapshot;
  mOldError: TAtlasCiFetchError;
  mLeft: Int64;
begin
  for mSprint in TAtlasTrackerSprint.PreviousSprints(Outcome.Snapshot.Sprints, Outcome.Snapshot.Sprint,
    TAtlasTrackerSprint.cVelocitySprints) do
  begin
    // Abgeschlossene Sprints ändern sich nicht: einmal fragen, dann aus dem Zwischenspeicher.
    mLeft := TAtlasTrackerSprint.cTimeoutMs - Watch.ElapsedMilliseconds;
    if TAtlasSprintLoad.CachedSummary(Files, Folder, Target, Outcome.Snapshot.Board.Id, mSprint.Id, mSummary) then
    begin
      Outcome.Previous := Outcome.Previous + [mSummary];
    end
    else if mLeft < TAtlasSprintLoad.cMinLeftMs then
    begin
      Break;
    end
    else if Boards.LoadBoard(TAtlasBoardRequest.Create(Target, Transport, Outcome.Snapshot.Board.Id, mSprint.Id,
      Integer(mLeft)), mOld, mOldError) then
    begin
      mSummary := TAtlasTrackerSprint.Summarize(mOld, Outcome.Calendar, TAtlasSprintLoad.NowUtc);
      TAtlasSprintLoad.SaveSummary(Files, Folder, Target, Outcome.Snapshot.Board.Id, mSummary);
      Outcome.Previous := Outcome.Previous + [mSummary];
    end;
  end;
end;

{ TAtlasSprintState }

procedure TAtlasSprintState.Restore(const AFiles: IAtlasTrackerFiles; const AFolder: string;
  const ATarget: TAtlasTrackerTarget; const ACacheName,
  AWorkDaysName: string);
var
  mSprint: TAtlasBoardSprint;
  mSummary: TAtlasSprintSummary;
  mReport: TAtlasSprintReport;
  mFile, mText: string;
begin
  Stale := False;
  Error := TAtlasCiFetchError.None;
  Previous := nil;
  WithPrevious := False;
  Report := Default(TAtlasSprintReport);
  WithReport := False;
  Calendar := TAtlasSprintCalendar.WorkWeek;
  HasSnapshot := TAtlasTrackerBoard.Load(AFiles, AFolder, ATarget, ACacheName, Snapshot);
  if not HasSnapshot then
  begin
    Snapshot := TAtlasBoardSnapshot.Empty;
  end;
  mFile := TAtlasTrackerBoard.CacheFile(AFolder, ATarget, AWorkDaysName);
  if (mFile <> '') and TAtlasTrackerBoard.ReadText(AFiles, mFile, mText) then
  begin
    Calendar := TAtlasSprintCalendar.FromText(mText);
  end;
  if not HasSnapshot then
  begin
    Exit;
  end;
  for mSprint in TAtlasTrackerSprint.PreviousSprints(Snapshot.Sprints, Snapshot.Sprint,
    TAtlasTrackerSprint.cVelocitySprints) do
  begin
    if TAtlasSprintLoad.CachedSummary(AFiles, AFolder, ATarget, Snapshot.Board.Id, mSprint.Id, mSummary) then
    begin
      Previous := Previous + [mSummary];
    end;
  end;
  if TAtlasSprintLoad.CachedReport(AFiles, AFolder, ATarget, mReport) and
    mReport.Fits(Snapshot.Board.Id, Snapshot.Sprint.Id) then
  begin
    Report := mReport;
    // Von früher: Sein letzter Tag war womöglich noch nicht zu Ende.
    Report.Outdated := True;
  end;
end;

procedure TAtlasSprintState.Fail(AError: TAtlasCiFetchError);
begin
  Stale := True;
  Error := AError;
end;

procedure TAtlasSprintState.Take(const AResult: TAtlasSprintResult; ANow: TDateTime);
begin
  Snapshot := AResult.Snapshot;
  Snapshot.Fetched := ANow;
  HasSnapshot := True;
  Stale := False;
  Error := TAtlasCiFetchError.None;
  Previous := AResult.Previous;
  WithPrevious := AResult.WithPrevious;
  WithReport := AResult.WithReport;
  if AResult.ReportPending and Report.Fits(Snapshot.Board.Id, Snapshot.Sprint.Id) then
  begin
    // Der letzte Bericht dieses Sprints gilt weiter, bis der Tracker wieder einen hat oder keinen mehr.
    Report.Outdated := True;
  end
  else
  begin
    Report := AResult.Report;
  end;
  if AResult.CalendarKnown then
  begin
    Calendar := AResult.Calendar;
  end;
end;

function TAtlasSprintState.Lacks(ACompare, AReport: Boolean): Boolean;
begin
  Result := (ACompare and not WithPrevious) or (AReport and not WithReport);
end;

{ TAtlasSprintLoad }

class function TAtlasSprintLoad.CachedSummary(const AFiles: IAtlasTrackerFiles; const AFolder: string;
  const ATarget: TAtlasTrackerTarget;
  const ABoardId, ASprintId: string; out ASummary: TAtlasSprintSummary): Boolean;
var
  mFile, mText: string;
begin
  ASummary := Default(TAtlasSprintSummary);
  mFile := TAtlasTrackerBoard.CacheFile(AFolder, ATarget, TAtlasTrackerSprint.SummaryName(ABoardId, ASprintId));
  Result := (mFile <> '') and TAtlasTrackerBoard.ReadText(AFiles, mFile, mText) and
    TAtlasTrackerSprint.SummaryFromJson(mText, ASummary);
end;

class procedure TAtlasSprintLoad.SaveSummary(const AFiles: IAtlasTrackerFiles; const AFolder: string;
  const ATarget: TAtlasTrackerTarget;
  const ABoardId: string; const ASummary: TAtlasSprintSummary);
var
  mFile: string;
begin
  mFile := TAtlasTrackerBoard.CacheFile(AFolder, ATarget, TAtlasTrackerSprint.SummaryName(ABoardId, ASummary.Id));
  if mFile <> '' then
  begin
    TAtlasTrackerBoard.WriteText(AFiles, mFile, TAtlasTrackerSprint.SummaryToJson(ASummary));
  end;
end;

class function TAtlasSprintLoad.CachedReport(const AFiles: IAtlasTrackerFiles; const AFolder: string;
  const ATarget: TAtlasTrackerTarget;
  out AReport: TAtlasSprintReport): Boolean;
var
  mFile, mText: string;
begin
  AReport := Default(TAtlasSprintReport);
  mFile := TAtlasTrackerBoard.CacheFile(AFolder, ATarget, cReportName);
  Result := (mFile <> '') and TAtlasTrackerBoard.ReadText(AFiles, mFile, mText) and
    TAtlasSprintReportCurve.FromJson(mText, AReport);
end;

class procedure TAtlasSprintLoad.SaveReport(const AFiles: IAtlasTrackerFiles; const AFolder: string;
  const ATarget: TAtlasTrackerTarget;
  const AReport: TAtlasSprintReport);
var
  mFile: string;
begin
  mFile := TAtlasTrackerBoard.CacheFile(AFolder, ATarget, cReportName);
  if mFile = '' then
  begin
    Exit;
  end;
  if Length(AReport.Points) > 0 then
  begin
    TAtlasTrackerBoard.WriteText(AFiles, mFile, TAtlasSprintReportCurve.ToJson(AReport));
  end
  else
  begin
    AFiles.DeleteFile(mFile);
  end;
end;

class function TAtlasSprintLoad.Due(ALoadedTick, ANowMs: UInt64; ADueMinutes: Integer; ALacks: Boolean): Boolean;
begin
  Result := (ALoadedTick = 0) or (ANowMs - ALoadedTick >= UInt64(ADueMinutes) * cMsPerMinute) or ALacks;
end;

class function TAtlasSprintLoad.NowUtc: TDateTime;
begin
  Result := TTimeZone.Local.ToUniversalTime(Now);
end;

end.
