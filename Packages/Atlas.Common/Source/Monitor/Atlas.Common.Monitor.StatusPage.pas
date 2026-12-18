/// <summary>Statusseite der Atlas-Server im Browser (#1902): Übersicht und Zeile je Server als HTML und JSON aus den
/// Statusdateien.</summary>
/// <remarks>
/// Statusseite der Atlas-Server (#1902), Inhalt ohne Sockets und ohne Windows: Zahl der Server, Speicher gesamt und
/// schlechtester Zustand, je Server Art, Ziel, Zustand, Stand (Fortschritt oder längste Anfrage), Speicher, pid und
/// Version. Die Zellen kommen aus TMonitorServers, also aus denselben Texten wie der Reiter „Server“ von AtlasMonitor.
/// Die Seite lädt sich alle cRefreshSeconds neu (ohne Skript) und folgt der Sprache der Servertexte (--locale).
/// Bewusst nicht enthalten: Protokolldatei, alle Arbeitsbereiche, ausführlicher LSP-Status und MCP-Statistik der
/// Statusdatei; die Seite zeigt nur, was für den Überblick nötig ist. Den HTTP-Teil (nur 127.0.0.1) stellt
/// Atlas.Common.Http.Server mit dem Listener der Plattform.</remarks>
unit Atlas.Common.Monitor.StatusPage;

interface

uses
  System.SysUtils,
  Atlas.Common.Http.Server,
  Atlas.Common.Diagnostics.StatusFile;

type
  /// <summary>Liefert die Einträge der Statusdateien (bei jeder Anfrage neu gelesen).</summary>
  TMonitorStatusEntriesFunc = reference to function: TArray<TServerStatusEntry>;

  TMonitorStatusPage = record
  public const
    /// <summary>Pfad der Daten als JSON; die Seite selbst liegt unter /.</summary>
    cJsonPath = '/status.json';
    /// <summary>Abstand, in dem sich die Seite neu lädt (die Server schreiben alle 5 s).</summary>
    cRefreshSeconds = 5;
  public
    /// <summary>Einträge, die höchstens TServerStatusFile.cMaxAgeSeconds alt sind; ältere stammen von beendeten
    /// Prozessen.</summary>
    class function Current(const AEntries: TArray<TServerStatusEntry>; ANow: TDateTime):
      TArray<TServerStatusEntry>; static;
    /// <summary>Stand eines Servers: „x von y“ bei Fortschritt, sonst die längste laufende Anfrage mit Dauer, sonst
    /// ''.</summary>
    class function ProgressText(const AEntry: TServerStatusEntry): string; static;
    /// <summary>Seite mit Übersicht und Tabelle aller AEntries (ungefiltert) in der aktuellen Sprache.</summary>
    class function Html(const AEntries: TArray<TServerStatusEntry>; ANow: TDateTime): string; static;
    /// <summary>Übersicht und Server als JSON-Text (count, memoryBytes, health, servers).</summary>
    class function Json(const AEntries: TArray<TServerStatusEntry>; ANow: TDateTime): string; static;
    /// <summary>Beantwortet / mit der Seite und cJsonPath mit JSON aus den aktuellen Einträgen von AEntries, alles
    /// andere mit 404.</summary>
    class function Handler(const AEntries: TMonitorStatusEntriesFunc): THttpHandler; static;
  end;

implementation

uses
  System.DateUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Common.Http.Messages,
  Atlas.Text.Entities,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Monitor.Servers;

type
  {$SCOPEDENUMS ON}
  TStatusPageText = (Title, Overview, NoServers, ColumnProgress, ProgressValue, RunningRequest, Footer, JsonLink);
  {$SCOPEDENUMS OFF}

const
  cTexts: array[TStatusPageText] of TAtlasText = (
    (De: 'Atlas-Server'; En: 'Atlas servers'),
    (De: 'Server: %d · Speicher gesamt: %d MB · Zustand: %s'; En: 'Servers: %d · Total memory: %d MB · State: %s'),
    (De: 'Keine Atlas-Server laufen.'; En: 'No Atlas servers are running.'),
    (De: 'Stand'; En: 'Progress'),
    (De: '%d von %d'; En: '%d of %d'),
    (De: '%s seit %d s'; En: '%s for %d s'),
    (De: 'Nur lesend, lädt sich alle %d s neu.'; En: 'Read-only, reloads every %d s.'),
    (De: 'Daten als JSON'; En: 'Data as JSON'));

  cHealthCodes: array[TMonitorHealth] of string = ('idle', 'working', 'hanging');
  cMegabyte = 1024 * 1024;
  /// <summary>Die Spalte „Stand“ steht hinter dem Zustand.</summary>
  cProgressColumn = 3;
  cStyle = 'body{font-family:system-ui,sans-serif;margin:16px;color:#1f2328;background:#fff}h1{font-size:20px}' +
    'table{border-collapse:collapse}th,td{border-bottom:1px solid #d0d7de;padding:4px 8px;text-align:left}' +
    'th{background:#f6f8fa}@media (prefers-color-scheme:dark){body{color:#e6edf3;background:#0d1117}' +
    'th{background:#161b22}th,td{border-color:#30363d}}';

/// <summary>Speicher aller AEntries in Byte.</summary>
function TotalMemory(const AEntries: TArray<TServerStatusEntry>): Int64;
var
  mEntry: TServerStatusEntry;
begin
  Result := 0;
  for mEntry in AEntries do
  begin
    Inc(Result, mEntry.MemoryBytes);
  end;
end;

/// <summary>Zahl AValue unter AName, auch 0 (TJsonBuild.AddNumber ließe sie weg).</summary>
procedure AddCount(AObject: TJSONObject; const AName: string; AValue: Int64);
begin
  AObject.AddPair(AName, TJSONNumber.Create(AValue));
end;

/// <summary>Zeile der Tabelle aus ACells, jede Zelle maskiert, in ATag (th oder td).</summary>
function Row(const ACells: TArray<string>; const ATag: string): string;
var
  mCell: string;
begin
  Result := '<tr>';
  for mCell in ACells do
  begin
    Result := Result + '<' + ATag + '>' + TTextEntities.Encode(mCell) + '</' + ATag + '>';
  end;
  Result := Result + '</tr>';
end;

/// <summary>AItems mit AItem an der Stelle AIndex.</summary>
function Inserted(const AItems: TArray<string>; AIndex: Integer; const AItem: string): TArray<string>;
begin
  Result := Copy(AItems, 0, AIndex) + [AItem] + Copy(AItems, AIndex, MaxInt);
end;

/// <summary>Tabelle aller AEntries mit Kopf.</summary>
function Table(const AEntries: TArray<TServerStatusEntry>; ANow: TDateTime): string;
var
  mEntry: TServerStatusEntry;
begin
  Result := '<table>' + Row(Inserted(TMonitorServers.ColumnTitles, cProgressColumn,
    cTexts[TStatusPageText.ColumnProgress].Text), 'th');
  for mEntry in AEntries do
  begin
    Result := Result + Row(Inserted(TMonitorServers.Columns(mEntry, ANow), cProgressColumn,
      TMonitorStatusPage.ProgressText(mEntry)), 'td');
  end;
  Result := Result + '</table>';
end;

/// <summary>Eintrag AEntry als JSON-Objekt ohne Protokolldatei, Wurzeln und ausführlichen Status.</summary>
function ServerJson(const AEntry: TServerStatusEntry; ANow: TDateTime): TJSONObject;
begin
  Result := TJSONObject.Create;
  AddCount(Result, 'pid', AEntry.Pid);
  Result.AddPair('kind', AEntry.KindOrLsp);
  Result.AddPair('command', AEntry.Command);
  Result.AddPair('target', TMonitorServers.PlaceOf(AEntry));
  Result.AddPair('state', AEntry.State);
  Result.AddPair('health', cHealthCodes[TMonitorServers.HealthOf(AEntry, ANow)]);
  AddCount(Result, 'memoryBytes', AEntry.MemoryBytes);
  Result.AddPair('version', AEntry.Version);
  Result.AddPair('started', TJsonBuild.IsoTime(AEntry.Started));
  Result.AddPair('written', TJsonBuild.IsoTime(AEntry.Written));
  AddCount(Result, 'running', AEntry.Running);
  Result.AddPair('runningMethod', AEntry.RunningMethod);
  AddCount(Result, 'runningMs', AEntry.RunningMs);
  AddCount(Result, 'done', AEntry.Done);
  AddCount(Result, 'total', AEntry.Total);
  AddCount(Result, 'timeouts', AEntry.Timeouts);
  AddCount(Result, 'errors', AEntry.Errors);
end;

{ TMonitorStatusPage }

class function TMonitorStatusPage.Current(const AEntries: TArray<TServerStatusEntry>; ANow: TDateTime):
  TArray<TServerStatusEntry>;
var
  mEntry: TServerStatusEntry;
begin
  Result := nil;
  for mEntry in AEntries do
  begin
    if SecondsBetween(ANow, mEntry.Written) <= TServerStatusFile.cMaxAgeSeconds then
    begin
      Result := Result + [mEntry];
    end;
  end;
end;

class function TMonitorStatusPage.ProgressText(const AEntry: TServerStatusEntry): string;
begin
  if AEntry.Total > 0 then
  begin
    Result := cTexts[TStatusPageText.ProgressValue].Fmt([AEntry.Done, AEntry.Total]);
  end
  else if AEntry.Running > 0 then
  begin
    Result := cTexts[TStatusPageText.RunningRequest].Fmt([AEntry.RunningMethod, AEntry.RunningMs div 1000]);
  end
  else
  begin
    Result := '';
  end;
end;

class function TMonitorStatusPage.Html(const AEntries: TArray<TServerStatusEntry>; ANow: TDateTime): string;
var
  mBody: string;
begin
  if AEntries = nil then
  begin
    mBody := '<p>' + TTextEntities.Encode(cTexts[TStatusPageText.NoServers].Text) + '</p>';
  end
  else
  begin
    mBody := '<p>' + TTextEntities.Encode(cTexts[TStatusPageText.Overview].Fmt([Length(AEntries),
      TotalMemory(AEntries) div cMegabyte, TMonitorServers.HealthText(TMonitorServers.Overall(AEntries, ANow))])) +
      '</p>' + Table(AEntries, ANow);
  end;
  Result := '<!DOCTYPE html><html lang="' + TAtlasLocale.Code(TAtlasLocale.Language) + '"><head>' +
    '<meta charset="utf-8"><meta http-equiv="refresh" content="' + IntToStr(cRefreshSeconds) + '">' +
    '<title>' + TTextEntities.Encode(cTexts[TStatusPageText.Title].Text) + '</title><style>' + cStyle +
    '</style></head><body><h1>' + TTextEntities.Encode(cTexts[TStatusPageText.Title].Text) + '</h1>' + mBody +
    '<p>' + TTextEntities.Encode(cTexts[TStatusPageText.Footer].Fmt([cRefreshSeconds])) + ' <a href="' + cJsonPath +
    '">' + TTextEntities.Encode(cTexts[TStatusPageText.JsonLink].Text) + '</a></p></body></html>';
end;

class function TMonitorStatusPage.Json(const AEntries: TArray<TServerStatusEntry>; ANow: TDateTime): string;
var
  mRoot: TJSONObject;
  mServers: TJSONArray;
  mEntry: TServerStatusEntry;
begin
  mRoot := TJSONObject.Create;
  AddCount(mRoot, 'count', Length(AEntries));
  AddCount(mRoot, 'memoryBytes', TotalMemory(AEntries));
  mRoot.AddPair('health', cHealthCodes[TMonitorServers.Overall(AEntries, ANow)]);
  mServers := TJSONArray.Create;
  mRoot.AddPair('servers', mServers);
  for mEntry in AEntries do
  begin
    mServers.AddElement(ServerJson(mEntry, ANow));
  end;
  Result := TJsonBuild.TextAndFree(mRoot);
end;

class function TMonitorStatusPage.Handler(const AEntries: TMonitorStatusEntriesFunc): THttpHandler;
var
  mEntries: TMonitorStatusEntriesFunc;
begin
  mEntries := AEntries;
  Result :=
    function(const ARequest: THttpRequest): THttpResponse
    var
      mNow: TDateTime;
    begin
      mNow := Now;
      if ARequest.Path = '/' then
      begin
        Result := THttpResponse.Text(200, 'text/html', Html(Current(mEntries(), mNow), mNow));
      end
      else if ARequest.Path = cJsonPath then
      begin
        Result := THttpResponse.Text(200, 'application/json', Json(Current(mEntries(), mNow), mNow));
      end
      else
      begin
        Result := THttpResponse.Text(404, 'text/plain', THttpWire.Reason(404));
      end;
    end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Monitor.StatusPage', cTexts);

end.
