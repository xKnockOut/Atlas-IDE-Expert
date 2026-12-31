/// <summary>Ablage der erfassten Zeit in time.json, ohne VCL und Open Tools API.</summary>
/// <remarks>
/// Ablage der erfassten Zeit (#1267) ohne VCL und Open Tools API: die Spannen
/// der Uhr (TAtlasTimeClock) in time.json (TAtlasTimeFile, mit Sperrdatei).
/// - Scheitert das Schreiben (gesperrt, unlesbar), bleiben Spannen, Abzüge und
///   Korrekturen in ihrer Reihenfolge im Speicher und gehen beim nächsten Mal
///   mit (#4535); der Aufrufer erfährt nur den ersten Fehlschlag einer Reihe
///   (AFailed im Konstruktor).
/// - Was aussteht, zählt schon: Summen und Read zeigen den Stand der Datei mit
///   allem, was noch nicht dort steht. Gebuchte Zeit wird so nicht noch einmal
///   angeboten.
/// Nur in einem Thread benutzen.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.TimeStore;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Internals.TimeLog,
  Atlas.IDE.Tracker.Issues.Internals.TimeClock,
  Atlas.IDE.Tracker.Issues.Contract.Time,
  Atlas.IDE.Tracker.Issues.Contract.Files;

type
  TAtlasTimeStore = class
  private
    FPath: string;
    /// <summary>Dateizugriff.</summary>
    FFiles: IAtlasTrackerFiles;
    FClock: TAtlasTimeClock;
    FFailed: TProc;
    // Zuletzt gelesener oder geschriebener Stand der Datei und Änderungen, die noch nicht dort stehen (älteste zuerst).
    FKnown: TAtlasTimeLog;
    FPending: TArray<TAtlasTimeLogChange>;
    FFileFailed: Boolean;
    /// <summary>AChange zu den ausstehenden Änderungen nehmen; nil ohne Wirkung.</summary>
    procedure Enqueue(const AChange: TAtlasTimeLogChange);
    /// <summary>Die ausstehenden Änderungen auf ALog anwenden, älteste zuerst.</summary>
    procedure ApplyPending(var ALog: TAtlasTimeLog);
    /// <summary>FKnown mit den ausstehenden Änderungen, als eigene Kopie.</summary>
    function Expected: TAtlasTimeLog;
  public
    /// <summary>APath: time.json; AClock: Uhr, deren Spannen hier landen (gehört dem Aufrufer); AFailed: erster
    /// Fehlschlag beim Schreiben nach einem Erfolg. AFiles: Dateizugriff.</summary>
    constructor Create(const APath: string; AClock: TAtlasTimeClock; const AFailed: TProc;
      const AFiles: IAtlasTrackerFiles);
    /// <summary>Spannen der Uhr schreiben und AChange (nil = nichts weiter) anwenden; False, wenn die Datei nicht
    /// geschrieben wurde (Spannen und AChange bleiben dann im Speicher).</summary>
    function Change(const AChange: TAtlasTimeLogChange): Boolean;
    /// <summary>Nur die Spannen der Uhr schreiben.</summary>
    procedure Flush;
    /// <summary>Summe von AIssue nach Read; 0, wenn die Datei nicht lesbar ist.</summary>
    function SavedTotal(const AIssue: TAtlasTimeIssue): Int64;
    /// <summary>Summe des Issues der Uhr: Datei plus noch nicht Geschriebenes.</summary>
    function CurrentTotal: Int64;
    /// <summary>Die Uhr zählt jetzt auf AIssue: dessen Summe aus der Datei übernehmen (keins: nichts).</summary>
    procedure Select(const AIssue: TAtlasTimeIssue);
    /// <summary>Gebucht oder verworfen: genau ASeconds von AIssue abziehen.</summary>
    procedure Subtract(const AIssue: TAtlasTimeIssue; ASeconds: Int64);
    /// <summary>Zeit von AIssue von Hand auf ASeconds setzen (heute ist AToday).</summary>
    procedure SetTotal(const AIssue: TAtlasTimeIssue; ASeconds: Int64; AToday: TDateTime);
    /// <summary>Stand der Datei mit den noch nicht geschriebenen Änderungen; False, wenn sie nicht lesbar ist.
    /// </summary>
    function Read(out ALog: TAtlasTimeLog): Boolean;
    /// <summary>Keine Meldung mehr über AFailed (beim Abmelden).</summary>
    procedure Detach;
    /// <summary>Pfad der Datei time.json.</summary>
    property Path: string read FPath;
  end;

implementation

/// <summary>Änderung, die ASpans ins Protokoll aufnimmt; nil ohne Spannen.</summary>
function AddsSpans(const ASpans: TArray<TAtlasTimeSpan>): TAtlasTimeLogChange;
var
  mSpans: TArray<TAtlasTimeSpan>;
begin
  Result := nil;
  if Length(ASpans) = 0 then
  begin
    Exit;
  end;
  mSpans := ASpans;
  Result :=
    procedure(var ALog: TAtlasTimeLog)
    var
      mSpan: TAtlasTimeSpan;
    begin
      for mSpan in mSpans do
      begin
        ALog.Add(mSpan);
      end;
    end;
end;

{ TAtlasTimeStore }

constructor TAtlasTimeStore.Create(const APath: string; AClock: TAtlasTimeClock; const AFailed: TProc;
  const AFiles: IAtlasTrackerFiles);
begin
  inherited Create;
  FFiles := AFiles;
  FPath := APath;
  FKnown := TAtlasTimeLog.Empty;
  FClock := AClock;
  FFailed := AFailed;
end;

procedure TAtlasTimeStore.Enqueue(const AChange: TAtlasTimeLogChange);
begin
  if Assigned(AChange) then
  begin
    SetLength(FPending, Length(FPending) + 1);
    FPending[High(FPending)] := AChange;
  end;
end;

procedure TAtlasTimeStore.ApplyPending(var ALog: TAtlasTimeLog);
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FPending) do
  begin
    FPending[mIndex](ALog);
  end;
end;

function TAtlasTimeStore.Expected: TAtlasTimeLog;
begin
  Result := FKnown;
  // Die Änderungen schreiben in die Einträge; ohne Kopie träfen sie auch FKnown.
  Result.Entries := Copy(FKnown.Entries);
  ApplyPending(Result);
end;

function TAtlasTimeStore.Change(const AChange: TAtlasTimeLogChange): Boolean;
var
  mLog: TAtlasTimeLog;
begin
  // Erst die Arbeit bis hierher, dann die Änderung; beides nach dem, was noch aussteht.
  Enqueue(AddsSpans(FClock.Take));
  Enqueue(AChange);
  Result := TAtlasTimeFile.Update(FFiles, FPath,
    procedure(var ALog: TAtlasTimeLog)
    begin
      ApplyPending(ALog);
    end, mLog);
  if not Result then
  begin
    if not FFileFailed then
    begin
      FFileFailed := True;
      if Assigned(FFailed) then
      begin
        FFailed();
      end;
    end;
    Exit;
  end;
  FPending := nil;
  FFileFailed := False;
  FKnown := mLog;
end;

procedure TAtlasTimeStore.Flush;
begin
  Change(nil);
end;

function TAtlasTimeStore.SavedTotal(const AIssue: TAtlasTimeIssue): Int64;
var
  mLog: TAtlasTimeLog;
begin
  Result := 0;
  if Read(mLog) then
  begin
    Result := mLog.Total(AIssue);
  end;
end;

function TAtlasTimeStore.CurrentTotal: Int64;
begin
  Result := Expected.Total(FClock.Issue) + FClock.Unsaved;
end;

procedure TAtlasTimeStore.Select(const AIssue: TAtlasTimeIssue);
var
  mLog: TAtlasTimeLog;
begin
  // Unlesbar: Der bekannte Stand gilt weiter.
  if not AIssue.IsEmpty and TAtlasTimeFile.Read(FFiles, FPath, mLog) then
  begin
    FKnown := mLog;
  end;
end;

procedure TAtlasTimeStore.Subtract(const AIssue: TAtlasTimeIssue; ASeconds: Int64);
begin
  Change(
    procedure(var ALog: TAtlasTimeLog)
    begin
      ALog.Subtract(AIssue, ASeconds);
    end);
end;

procedure TAtlasTimeStore.SetTotal(const AIssue: TAtlasTimeIssue; ASeconds: Int64; AToday: TDateTime);
begin
  Change(
    procedure(var ALog: TAtlasTimeLog)
    begin
      ALog.SetTotal(AIssue, ASeconds, AToday);
    end);
end;

function TAtlasTimeStore.Read(out ALog: TAtlasTimeLog): Boolean;
begin
  Result := TAtlasTimeFile.Read(FFiles, FPath, ALog);
  if Result then
  begin
    ApplyPending(ALog);
  end;
end;

procedure TAtlasTimeStore.Detach;
begin
  FFailed := nil;
end;

end.
