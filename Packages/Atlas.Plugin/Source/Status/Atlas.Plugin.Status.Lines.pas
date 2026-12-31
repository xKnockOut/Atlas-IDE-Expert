/// <summary>Feste Zeilen des Atlas-Statusfelds (#591) für Server, Version, Index und aktive Datei: Text, Zustand,
/// Kurztext und Kachel.</summary>
/// <remarks>
/// Feste Zeilen des Atlas-Statusfelds (#591), ohne VCL und Open Tools API:
/// Text, Zustand und Kurztext für Server, Index und aktive Datei aus den
/// Daten, die die IDE-Schicht sammelt.
/// - Server: nicht gestartet (neutral), wird gestartet (gelb), läuft seit
///   Uhrzeit (grün; gelb ab SlowMs mittlerer Antwortzeit), von Atlas beendet
///   (neutral), abgestürzt mit Zeitpunkt und Ursache (Exit-Code)
///   oder Start fehlgeschlagen (rot).
///   Antwortzeit über die letzten 50 Anfragen (#28).
/// - Index: wird aufgebaut (gelb, mit Prozent) oder Anzahl Units (grün) mit
///   Zeitpunkt der letzten vollständigen Indizierung; läuft der Server nicht,
///   die gespeicherten Werte mit „Stand vom …“ (neutral, #754).
/// - Version (#495, #754): installierte Version, gelb mit Versionsnummer,
///   wenn ein Update bereitsteht.
/// - Datei: Kodierung und Zeilenende (#121); gemischte Zeilenenden gelb,
///   eine gewählte Umstellung wird beim nächsten Speichern geschrieben.
/// Brief/Detail liefern je Zeile die Kurzform für die Zustandskachel der
/// Willkommensseite (#754); Zustand und Aktion bleiben dieselben.
/// </remarks>
unit Atlas.Plugin.Status.Lines;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Status.Contract,
  Atlas.Plugin.Files.Format;

type
{$SCOPEDENUMS ON}
  TAtlasServerPhase = (NotStarted, Starting, Running, Stopped, Failed);
{$SCOPEDENUMS OFF}

  TAtlasServerInfo = record
    Phase: TAtlasServerPhase;
    /// <summary>Version aus serverInfo der Antwort auf initialize; '' = unbekannt.</summary>
    Version: string;
    /// <summary>Mittlere Antwortzeit der letzten Anfragen in ms und deren Anzahl.</summary>
    AverageMs: Double;
    Samples: Integer;
    /// <summary>Grund bei Failed (ohne Pfade); bei einem abgestürzten Server die Ursache, etwa
    /// „Stapelüberlauf (0xC00000FD)“.</summary>
    Error: string;
    /// <summary>Beginn der Phase in Ortszeit: Start bei Running, Ende bei Stopped und Failed; 0 = unbekannt
    /// (#754).</summary>
    Since: TDateTime;
    /// <summary>Stopped: von Atlas beendet (Neustart, Abschalten), nicht abgestürzt (#754).</summary>
    Ended: Boolean;
    /// <summary>Anfragen, die der Server nach zwei Abstürzen an derselben Datei überspringt (Sicherheitsnetz,
    /// #1355); bei Running gelb.</summary>
    Skipped: Integer;
  end;

  TAtlasIndexInfo = record
    /// <summary>Units im Index; -1 = unbekannt.</summary>
    Units: Integer;
    Indexing: Boolean;
    /// <summary>Fortschritt beim Aufbau; -1 = unbekannt.</summary>
    Percent: Integer;
    /// <summary>Ende der letzten vollständigen Indizierung in Ortszeit; 0 = unbekannt (#754).</summary>
    FullAt: TDateTime;
    /// <summary>Der Server läuft nicht: Units und FullAt sind gespeicherte Werte vom Zeitpunkt StoredAt
    /// (#754).</summary>
    Offline: Boolean;
    /// <summary>Stand der gespeicherten Werte in Ortszeit; 0 = keine gespeicherten Werte.</summary>
    StoredAt: TDateTime;
  end;

  /// <summary>Installierte Version und Ergebnis der Update-Prüfung (#495) für die Zeile „Version“ (#754).</summary>
  TAtlasVersionInfo = record
    Installed: string;
    /// <summary>Neuere Version, die bereitsteht; '' = keine bekannt.</summary>
    Available: string;
    /// <summary>updates.check an.</summary>
    CheckEnabled: Boolean;
    /// <summary>Schon einmal erfolgreich oder vergeblich geprüft.</summary>
    Checked: Boolean;
    /// <summary>Stand der Installation des Updates (#1519), z. B. „wird beim Beenden installiert“; '' = keine.
    /// </summary>
    Install: string;
    /// <summary>Fehlerart der letzten Abfrage, z. B. „HTTP 407“; '' = sie ist gelungen oder es gab noch keine.
    /// </summary>
    Failure: string;
  end;

  TAtlasFileInfo = record
    /// <summary>Name ohne Pfad; '' = keine Datei aktiv.</summary>
    Name: string;
    Known: Boolean;
    Format: TAtlasFileFormat;
    /// <summary>Gewählte Umstellung, die beim Speichern geschrieben wird.</summary>
    HasTarget: Boolean;
    Target: TAtlasFileFormat;
  end;

  TAtlasStatusLines = class
  public const
    cServerId = 'atlas.server';
    cIndexId = 'atlas.index';
    cFileId = 'atlas.file';
    /// <summary>Speicher der IDE: Adressraum, GDI- und USER-Objekte (#4010).</summary>
    cMemoryId = 'atlas.memory';
    /// <summary>Installierte Version und Update (#495, #754); gemeldet von der Update-Prüfung.</summary>
    cVersionId = 'atlas.version';
    /// <summary>Kennungen anderer Zeilen, die die Zustandskachel (#754) liest: Diagnosemodus (#479) und
    /// Einrichtung (#625, wie TAtlasSetupChecklist.cStatusId).</summary>
    cDiagnosticModeId = 'atlas.diagnosticMode';
    cSetupId = 'atlas.setup';
    cServerOrder = 0;
    cVersionOrder = 1;
    cIndexOrder = 10;
    cFileOrder = 20;
    /// <summary>Ab dieser mittleren Antwortzeit gilt der Server als langsam.</summary>
    cSlowMs = 500;
    /// <summary>Status-Befehl des Servers (#28); liefert u. a. "units".</summary>
    cStatusCommand = 'atlas.server.status';
    /// <summary>Befehl des Servers, der den Index neu aufbaut.</summary>
    cRebuildIndexCommand = 'atlas.server.rebuildIndex';
    /// <summary>Abstand der Abfrage im Hintergrund (Antwortzeit, Units).</summary>
    cPollMs = 5000;
  public
    /// <summary>Uhrzeit "19:02", an einem anderen Tag als ANow "14.10. 19:02"; '' für 0.</summary>
    class function When(AValue, ANow: TDateTime): string; static;
    /// <summary>Zeile „Server“ im Fenster zur aktuellen Uhrzeit.</summary>
    class function ServerText(const AInfo: TAtlasServerInfo): string; overload; static;
    /// <summary>Zeile „Server“ im Fenster: Phase, Startzeit, mittlere Antwortzeit und übersprungene Anfragen; Uhrzeiten
    /// relativ zu ANow.</summary>
    class function ServerText(const AInfo: TAtlasServerInfo; ANow: TDateTime): string; overload; static;
    /// <summary>Gelb beim Start und wenn der Server langsam ist oder Anfragen übersprungen hat, grün wenn er läuft,
    /// neutral wenn Atlas ihn beendet hat, sonst rot.</summary>
    class function ServerState(const AInfo: TAtlasServerInfo): TAtlasStatusState; static;
    /// <summary>Kurztext neben „Atlas“: startet, langsam, übersprungene Anfragen oder Fehler; '' wenn alles in Ordnung
    /// ist.</summary>
    class function ServerSummary(const AInfo: TAtlasServerInfo): string; static;
    /// <summary>Kurzform für die Zustandskachel (#754), z. B. "Server läuft".</summary>
    class function ServerBrief(const AInfo: TAtlasServerInfo): string; static;
    /// <summary>Zusatz rechts, z. B. "seit 19:02" oder "um 14:32" (Absturz).</summary>
    class function ServerDetail(const AInfo: TAtlasServerInfo): string; overload; static;
    /// <summary>Zusatz für die Zustandskachel, z. B. "seit 19:02"; Uhrzeiten relativ zu ANow.</summary>
    class function ServerDetail(const AInfo: TAtlasServerInfo; ANow: TDateTime): string; overload; static;
    /// <summary>Zeile „Index“ im Fenster zur aktuellen Uhrzeit.</summary>
    class function IndexText(const AInfo: TAtlasIndexInfo): string; overload; static;
    /// <summary>Zeile „Index“ im Fenster: Aufbau mit Prozent, Units samt letzter Indizierung oder ohne Server den
    /// gespeicherten Stand; Uhrzeiten relativ zu ANow.</summary>
    class function IndexText(const AInfo: TAtlasIndexInfo; ANow: TDateTime): string; overload; static;
    /// <summary>Gelb während der Indizierung, grün mit bekannten Units, sonst neutral.</summary>
    class function IndexState(const AInfo: TAtlasIndexInfo): TAtlasStatusState; static;
    /// <summary>Kurztext neben „Atlas“ während der Indizierung (Prozent bzw. „läuft“); sonst ''.</summary>
    class function IndexSummary(const AInfo: TAtlasIndexInfo): string; static;
    /// <summary>Kurzform für die Zustandskachel: Index wird aufgebaut, Zahl der Units oder unbekannt.</summary>
    class function IndexBrief(const AInfo: TAtlasIndexInfo): string; static;
    /// <summary>Fortschritt in Prozent, Zeitpunkt der letzten vollständigen Indizierung oder „Stand vom …“.</summary>
    class function IndexDetail(const AInfo: TAtlasIndexInfo): string; overload; static;
    /// <summary>Zusatz für die Zustandskachel; Uhrzeiten relativ zu ANow.</summary>
    class function IndexDetail(const AInfo: TAtlasIndexInfo; ANow: TDateTime): string; overload; static;
    /// <summary>True, wenn AInfo.Available neuer ist als AInfo.Installed (Vergleich durch den Aufrufer: Available
    /// ist nur gesetzt, wenn die Update-Prüfung sie als neuer gemeldet hat).</summary>
    class function UpdateAvailable(const AInfo: TAtlasVersionInfo): Boolean; static;
    /// <summary>Zeile „Version“ im Fenster: installierte Version und Ergebnis der Update-Prüfung.</summary>
    class function VersionText(const AInfo: TAtlasVersionInfo): string; static;
    /// <summary>Gelb mit Update oder nach einer gescheiterten Abfrage, grün nach einer Prüfung ohne Update, sonst
    /// neutral.</summary>
    class function VersionState(const AInfo: TAtlasVersionInfo): TAtlasStatusState; static;
    /// <summary>Kurztext neben „Atlas“: "Update x.y.z", wenn eines bereitsteht; sonst ''.</summary>
    class function VersionSummary(const AInfo: TAtlasVersionInfo): string; static;
    /// <summary>Kurzform für die Zustandskachel: das bereitstehende Update oder die installierte Version.</summary>
    class function VersionBrief(const AInfo: TAtlasVersionInfo): string; static;
    /// <summary>Zusatz für die Zustandskachel: Installationsweg bzw. installierte Version beim Update, sonst Stand der
    /// Update-Prüfung.</summary>
    class function VersionDetail(const AInfo: TAtlasVersionInfo): string; static;
    /// <summary>Zeile „Datei“ im Fenster: Name, Format und Format beim Speichern der aktiven Datei.</summary>
    class function FileText(const AInfo: TAtlasFileInfo): string; static;
    /// <summary>Gelb bei gemischten Zeilenenden, grün bei bekanntem Format, sonst (keine oder ungespeicherte Datei)
    /// neutral.</summary>
    class function FileState(const AInfo: TAtlasFileInfo): TAtlasStatusState; static;
    /// <summary>Units aus der JSON-Antwort von atlas.server.status als Text ("units": n); -1 ohne.</summary>
    class function UnitsOf(const AStatusJson: string): Integer; static;
  end;

implementation

uses
  System.JSON,
  Atlas.Plugin.Localization.Language;

{$SCOPEDENUMS ON}

type
  /// <summary>Benutzertexte dieser Unit (#1458).</summary>
  TLinesText = (N1RequestSkippedAfterA, RequestsSkippedAfterACrash, ServerRunning, Since, OnAverageOverTheLast, Slow,
    ServerStopped, ServerCrashed, AtText, ServerStarting, ServerStartFailed, ServerNotStarted, Starting,
    SkippedAfterACrash, ServerSlow, ServerCrashed2, ServerMissing, ServerStarting2, ServerRunning2,
    ServerRunningSlowly, ServerRunning3, ServerStopped2, ServerStartFailed2, ServerNotStarted2, Since2, AtText2,
    IndexUnitsAsOfServer, IndexServerNotRunning, IndexBuilding, UnitsSoFar, IndexUnits, FullyIndexed, IndexUnknown,
    IndexBuilding2, IndexUnknown2, AsOf, ServerNotRunning, Indexed, Ready, UpdateCheckOff, UpToDate, NotCheckedYet,
    Installed, UpdateCheckOff2, UpToDate2, NotCheckedYet2, FileNoneActive, FileNotSavedYet, FileText, OnSave,
    CheckFailed, CheckFailed2, VersionSuffix, IndexPercent, IndexBusy, VersionLine, UpdateSuffix);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TLinesText] of TAtlasUiText = (
    (De: '1 Anfrage übersprungen nach Absturz'; En: '1 request skipped after a crash'),
    (De: '%d Anfragen übersprungen nach Absturz'; En: '%d requests skipped after a crash'),
    (De: 'Server: läuft'; En: 'Server: running'),
    (De: ' seit '; En: ' since '),
    (De: ', %s im Mittel der letzten %d Anfragen'; En: ', %s on average over the last %d requests'),
    (De: ' (langsam)'; En: ' (slow)'),
    (De: 'Server: beendet'; En: 'Server: stopped'),
    (De: 'Server: abgestürzt'; En: 'Server: crashed'),
    (De: ' um '; En: ' at '),
    (De: 'Server: wird gestartet'; En: 'Server: starting'),
    (De: 'Server: Start fehlgeschlagen'; En: 'Server: start failed'),
    (De: 'Server: nicht gestartet'; En: 'Server: not started'),
    (De: 'startet'; En: 'starting'),
    (De: 'übersprungen nach Absturz'; En: 'skipped after a crash'),
    (De: 'Server langsam'; En: 'Server slow'),
    (De: 'Server abgestürzt'; En: 'Server crashed'),
    (De: 'Server fehlt'; En: 'Server missing'),
    (De: 'Server startet'; En: 'Server starting'),
    (De: 'Server läuft, '; En: 'Server running, '),
    (De: 'Server läuft langsam'; En: 'Server running slowly'),
    (De: 'Server läuft'; En: 'Server running'),
    (De: 'Server beendet'; En: 'Server stopped'),
    (De: 'Server-Start fehlgeschlagen'; En: 'Server start failed'),
    (De: 'Server nicht gestartet'; En: 'Server not started'),
    (De: 'seit '; En: 'since '),
    (De: 'um '; En: 'at '),
    (De: 'Index: %d Units, Stand vom %s (Server läuft nicht)'; En: 'Index: %d units, as of %s (server not running)'),
    (De: 'Index: Server läuft nicht'; En: 'Index: server not running'),
    (De: 'Index: wird aufgebaut'; En: 'Index: building'),
    (De: ', bisher %d Units'; En: ', %d units so far'),
    (De: 'Index: %d Units'; En: 'Index: %d units'),
    (De: ', vollständig indiziert '; En: ', fully indexed '),
    (De: 'Index: unbekannt'; En: 'Index: unknown'),
    (De: 'Index wird aufgebaut'; En: 'Index building'),
    (De: 'Index unbekannt'; En: 'Index unknown'),
    (De: 'Stand vom '; En: 'as of '),
    (De: 'Server läuft nicht'; En: 'Server not running'),
    (De: 'indiziert '; En: 'indexed '),
    (De: ' bereit'; En: ' ready'),
    (De: ' (Update-Prüfung aus)'; En: ' (update check off)'),
    (De: ' (aktuell)'; En: ' (up to date)'),
    (De: ' (noch nicht geprüft)'; En: ' (not checked yet)'),
    (De: 'installiert '; En: 'installed '),
    (De: 'Update-Prüfung aus'; En: 'Update check off'),
    (De: 'aktuell'; En: 'up to date'),
    (De: 'noch nicht geprüft'; En: 'not checked yet'),
    (De: 'Datei: keine aktiv'; En: 'File: none active'),
    (De: 'Datei %s: noch nicht gespeichert'; En: 'File %s: not saved yet'),
    (De: 'Datei %s: %s'; En: 'File %s: %s'),
    (De: ' → %s beim Speichern'; En: ' → %s on save'),
    (De: ' (Prüfung fehlgeschlagen)'; En: ' (check failed)'),
    (De: 'Prüfung fehlgeschlagen: %s'; En: 'check failed: %s'),
    (De: ', Version %s'; En: ', version %s'),
    (De: 'Index %d %%'; En: 'Index %d %%'),
    (De: 'Index …'; En: 'Index …'),
    (De: 'Version: Atlas %s'; En: 'Version: Atlas %s'),
    (De: ', Update %s'; En: ', update %s'));

function Milliseconds(AValue: Double): string;
begin
  Result := FormatFloat('0', AValue, TFormatSettings.Invariant) + ' ms';
end;

function IsSlow(const AInfo: TAtlasServerInfo): Boolean;
begin
  Result := (AInfo.Samples > 0) and (AInfo.AverageMs >= TAtlasStatusLines.cSlowMs);
end;

/// <summary>„1 Anfrage übersprungen nach Absturz“ (#1355); '' ohne.</summary>
function SkippedText(const AInfo: TAtlasServerInfo): string;
begin
  Result := '';
  if AInfo.Skipped = 1 then
  begin
    Result := cTexts[TLinesText.N1RequestSkippedAfterA].Text;
  end
  else if AInfo.Skipped > 1 then
  begin
    Result := cTexts[TLinesText.RequestsSkippedAfterACrash].Fmt([AInfo.Skipped]);
  end;
end;

{ TAtlasStatusLines }

class function TAtlasStatusLines.When(AValue, ANow: TDateTime): string;
begin
  if AValue <= 0 then
  begin
    Exit('');
  end;
  if Trunc(AValue) = Trunc(ANow) then
  begin
    Result := FormatDateTime('hh":"nn', AValue);
  end
  else
  begin
    Result := FormatDateTime('dd"."mm"." hh":"nn', AValue);
  end;
end;

class function TAtlasStatusLines.ServerText(const AInfo: TAtlasServerInfo): string;
begin
  Result := ServerText(AInfo, Now);
end;

function RunningText(const AInfo: TAtlasServerInfo; ANow: TDateTime): string;
begin
  Result := cTexts[TLinesText.ServerRunning].Text;
  if AInfo.Since > 0 then
  begin
    Result := Result + cTexts[TLinesText.Since].Text + TAtlasStatusLines.When(AInfo.Since, ANow);
  end;
  if AInfo.Samples > 0 then
  begin
    Result := Result + cTexts[TLinesText.OnAverageOverTheLast].Fmt([Milliseconds(AInfo.AverageMs),
      AInfo.Samples]);
    if AInfo.AverageMs >= TAtlasStatusLines.cSlowMs then
    begin
      Result := Result + cTexts[TLinesText.Slow].Text;
    end;
  end;
  if AInfo.Skipped > 0 then
  begin
    Result := Result + ', ' + SkippedText(AInfo);
  end;
end;

function StoppedText(const AInfo: TAtlasServerInfo; ANow: TDateTime): string;
begin
  if AInfo.Ended then
  begin
    Result := cTexts[TLinesText.ServerStopped].Text;
  end
  else
  begin
    Result := cTexts[TLinesText.ServerCrashed].Text;
  end;
  if AInfo.Since > 0 then
  begin
    Result := Result + cTexts[TLinesText.AtText].Text + TAtlasStatusLines.When(AInfo.Since, ANow);
  end;
  if not AInfo.Ended and (AInfo.Error <> '') then
  begin
    Result := Result + ' (' + AInfo.Error + ')';
  end;
end;

/// <summary>AFirst und ASecond mit ", " verbunden; leere fallen weg.</summary>
function Joined(const AFirst, ASecond: string): string;
begin
  if (AFirst <> '') and (ASecond <> '') then
  begin
    Result := AFirst + ', ' + ASecond;
  end
  else
  begin
    Result := AFirst + ASecond;
  end;
end;

class function TAtlasStatusLines.ServerText(const AInfo: TAtlasServerInfo; ANow: TDateTime): string;
begin
  case AInfo.Phase of
    TAtlasServerPhase.Starting:
      Result := cTexts[TLinesText.ServerStarting].Text;
    TAtlasServerPhase.Running:
      Result := RunningText(AInfo, ANow);
    TAtlasServerPhase.Stopped:
      Result := StoppedText(AInfo, ANow);
    TAtlasServerPhase.Failed:
      begin
        Result := cTexts[TLinesText.ServerStartFailed].Text;
        if AInfo.Error <> '' then
        begin
          Result := Result + ' (' + AInfo.Error + ')';
        end;
      end;
  else
    Result := cTexts[TLinesText.ServerNotStarted].Text;
  end;
  if AInfo.Version <> '' then
  begin
    Result := Result + cTexts[TLinesText.VersionSuffix].Fmt([AInfo.Version]);
  end;
end;

class function TAtlasStatusLines.ServerState(const AInfo: TAtlasServerInfo): TAtlasStatusState;
begin
  case AInfo.Phase of
    TAtlasServerPhase.Starting:
      Result := TAtlasStatusState.Yellow;
    TAtlasServerPhase.Running:
      // Übersprungene Anfragen (#1355) sichtbar wie ein langsamer Server.
      if IsSlow(AInfo) or (AInfo.Skipped > 0) then
      begin
        Result := TAtlasStatusState.Yellow;
      end
      else
      begin
        Result := TAtlasStatusState.Green;
      end;
    TAtlasServerPhase.Stopped:
      // Von Atlas beendet ist kein Fehler; abgestürzt schon.
      if AInfo.Ended then
      begin
        Result := TAtlasStatusState.Neutral;
      end
      else
      begin
        Result := TAtlasStatusState.Red;
      end;
    TAtlasServerPhase.Failed:
      Result := TAtlasStatusState.Red;
  else
    Result := TAtlasStatusState.Neutral;
  end;
end;

class function TAtlasStatusLines.ServerSummary(const AInfo: TAtlasServerInfo): string;
begin
  case AInfo.Phase of
    TAtlasServerPhase.Starting:
      Result := cTexts[TLinesText.Starting].Text;
    TAtlasServerPhase.Running:
      if AInfo.Skipped > 0 then
      begin
        Result := cTexts[TLinesText.SkippedAfterACrash].Text;
      end
      else if IsSlow(AInfo) then
      begin
        Result := cTexts[TLinesText.ServerSlow].Text;
      end
      else
      begin
        Result := '';
      end;
    TAtlasServerPhase.Stopped:
      if AInfo.Ended then
      begin
        Result := '';
      end
      else
      begin
        Result := cTexts[TLinesText.ServerCrashed2].Text;
      end;
    TAtlasServerPhase.Failed:
      Result := cTexts[TLinesText.ServerMissing].Text;
  else
    Result := '';
  end;
end;

class function TAtlasStatusLines.ServerBrief(const AInfo: TAtlasServerInfo): string;
begin
  case AInfo.Phase of
    TAtlasServerPhase.Starting:
      Result := cTexts[TLinesText.ServerStarting2].Text;
    TAtlasServerPhase.Running:
      if AInfo.Skipped > 0 then
      begin
        Result := cTexts[TLinesText.ServerRunning2].Text + SkippedText(AInfo);
      end
      else if IsSlow(AInfo) then
      begin
        Result := cTexts[TLinesText.ServerRunningSlowly].Text;
      end
      else
      begin
        Result := cTexts[TLinesText.ServerRunning3].Text;
      end;
    TAtlasServerPhase.Stopped:
      if AInfo.Ended then
      begin
        Result := cTexts[TLinesText.ServerStopped2].Text;
      end
      else
      begin
        Result := cTexts[TLinesText.ServerCrashed2].Text;
      end;
    TAtlasServerPhase.Failed:
      Result := cTexts[TLinesText.ServerStartFailed2].Text;
  else
    Result := cTexts[TLinesText.ServerNotStarted2].Text;
  end;
end;

class function TAtlasStatusLines.ServerDetail(const AInfo: TAtlasServerInfo): string;
begin
  Result := ServerDetail(AInfo, Now);
end;

class function TAtlasStatusLines.ServerDetail(const AInfo: TAtlasServerInfo; ANow: TDateTime): string;
var
  mSince, mMore: string;
begin
  mSince := '';
  mMore := '';
  case AInfo.Phase of
    TAtlasServerPhase.Running:
      begin
        if AInfo.Since > 0 then
        begin
          mSince := cTexts[TLinesText.Since2].Text + When(AInfo.Since, ANow);
        end;
        if AInfo.Skipped > 0 then
        begin
          mMore := SkippedText(AInfo);
        end;
      end;
    TAtlasServerPhase.Stopped:
      begin
        if AInfo.Since > 0 then
        begin
          mSince := cTexts[TLinesText.AtText2].Text + When(AInfo.Since, ANow);
        end;
        if not AInfo.Ended then
        begin
          mMore := AInfo.Error;
        end;
      end;
    TAtlasServerPhase.Failed:
      mMore := AInfo.Error;
    TAtlasServerPhase.NotStarted: ;
    TAtlasServerPhase.Starting: ;
  end;
  Result := Joined(mSince, mMore);
end;

class function TAtlasStatusLines.IndexText(const AInfo: TAtlasIndexInfo): string;
begin
  Result := IndexText(AInfo, Now);
end;

class function TAtlasStatusLines.IndexText(const AInfo: TAtlasIndexInfo; ANow: TDateTime): string;
begin
  if AInfo.Offline then
  begin
    // Ohne Server nur gespeicherte Werte (#754).
    if (AInfo.Units >= 0) and (AInfo.StoredAt > 0) then
    begin
      Result := cTexts[TLinesText.IndexUnitsAsOfServer].Fmt([AInfo.Units, When(AInfo.StoredAt, ANow)]);
    end
    else
    begin
      Result := cTexts[TLinesText.IndexServerNotRunning].Text;
    end;
  end
  else if AInfo.Indexing then
  begin
    Result := cTexts[TLinesText.IndexBuilding].Text;
    if AInfo.Percent >= 0 then
    begin
      Result := Result + Format(' (%d %%)', [AInfo.Percent]);
    end;
    if AInfo.Units >= 0 then
    begin
      Result := Result + cTexts[TLinesText.UnitsSoFar].Fmt([AInfo.Units]);
    end;
  end
  else if AInfo.Units >= 0 then
  begin
    Result := cTexts[TLinesText.IndexUnits].Fmt([AInfo.Units]);
    if AInfo.FullAt > 0 then
    begin
      Result := Result + cTexts[TLinesText.FullyIndexed].Text + When(AInfo.FullAt, ANow);
    end;
  end
  else
  begin
    Result := cTexts[TLinesText.IndexUnknown].Text;
  end;
end;

class function TAtlasStatusLines.IndexState(const AInfo: TAtlasIndexInfo): TAtlasStatusState;
begin
  if AInfo.Offline then
  begin
    Result := TAtlasStatusState.Neutral;
  end
  else if AInfo.Indexing then
  begin
    Result := TAtlasStatusState.Yellow;
  end
  else if AInfo.Units >= 0 then
  begin
    Result := TAtlasStatusState.Green;
  end
  else
  begin
    Result := TAtlasStatusState.Neutral;
  end;
end;

class function TAtlasStatusLines.IndexSummary(const AInfo: TAtlasIndexInfo): string;
begin
  if AInfo.Offline or not AInfo.Indexing then
  begin
    Result := '';
  end
  else if AInfo.Percent >= 0 then
  begin
    Result := cTexts[TLinesText.IndexPercent].Fmt([AInfo.Percent]);
  end
  else
  begin
    Result := cTexts[TLinesText.IndexBusy].Text;
  end;
end;

class function TAtlasStatusLines.IndexBrief(const AInfo: TAtlasIndexInfo): string;
begin
  if not AInfo.Offline and AInfo.Indexing then
  begin
    Result := cTexts[TLinesText.IndexBuilding2].Text;
  end
  else if (AInfo.Units >= 0) and (not AInfo.Offline or (AInfo.StoredAt > 0)) then
  begin
    Result := cTexts[TLinesText.IndexUnits].Fmt([AInfo.Units]);
  end
  else
  begin
    Result := cTexts[TLinesText.IndexUnknown2].Text;
  end;
end;

class function TAtlasStatusLines.IndexDetail(const AInfo: TAtlasIndexInfo): string;
begin
  Result := IndexDetail(AInfo, Now);
end;

class function TAtlasStatusLines.IndexDetail(const AInfo: TAtlasIndexInfo; ANow: TDateTime): string;
begin
  Result := '';
  if AInfo.Offline then
  begin
    if (AInfo.Units >= 0) and (AInfo.StoredAt > 0) then
    begin
      Result := cTexts[TLinesText.AsOf].Text + When(AInfo.StoredAt, ANow);
    end
    else
    begin
      Result := cTexts[TLinesText.ServerNotRunning].Text;
    end;
  end
  else if AInfo.Indexing then
  begin
    if AInfo.Percent >= 0 then
    begin
      Result := Format('%d %%', [AInfo.Percent]);
    end;
  end
  else if (AInfo.Units >= 0) and (AInfo.FullAt > 0) then
  begin
    Result := cTexts[TLinesText.Indexed].Text + When(AInfo.FullAt, ANow);
  end;
end;

class function TAtlasStatusLines.UpdateAvailable(const AInfo: TAtlasVersionInfo): Boolean;
begin
  Result := Trim(AInfo.Available) <> '';
end;

class function TAtlasStatusLines.VersionText(const AInfo: TAtlasVersionInfo): string;
begin
  Result := cTexts[TLinesText.VersionLine].Fmt([AInfo.Installed]);
  if UpdateAvailable(AInfo) then
  begin
    Result := Result + cTexts[TLinesText.UpdateSuffix].Fmt([AInfo.Available]) + cTexts[TLinesText.Ready].Text;
    if AInfo.Install <> '' then
    begin
      Result := Result + ' (' + AInfo.Install + ')';
    end;
  end
  else if not AInfo.CheckEnabled then
  begin
    Result := Result + cTexts[TLinesText.UpdateCheckOff].Text;
  end
  else if AInfo.Failure <> '' then
  begin
    // Ohne Antwort ist unbekannt, ob es eine neuere Version gibt: nie „aktuell“.
    Result := Result + cTexts[TLinesText.CheckFailed].Text;
  end
  else if AInfo.Checked then
  begin
    Result := Result + cTexts[TLinesText.UpToDate].Text;
  end
  else
  begin
    Result := Result + cTexts[TLinesText.NotCheckedYet].Text;
  end;
end;

class function TAtlasStatusLines.VersionState(const AInfo: TAtlasVersionInfo): TAtlasStatusState;
begin
  if UpdateAvailable(AInfo) or (AInfo.CheckEnabled and (AInfo.Failure <> '')) then
  begin
    Result := TAtlasStatusState.Yellow;
  end
  else if AInfo.CheckEnabled and AInfo.Checked then
  begin
    Result := TAtlasStatusState.Green;
  end
  else
  begin
    Result := TAtlasStatusState.Neutral;
  end;
end;

class function TAtlasStatusLines.VersionSummary(const AInfo: TAtlasVersionInfo): string;
begin
  if UpdateAvailable(AInfo) then
  begin
    Result := 'Update ' + AInfo.Available;
  end
  else
  begin
    Result := '';
  end;
end;

class function TAtlasStatusLines.VersionBrief(const AInfo: TAtlasVersionInfo): string;
begin
  if UpdateAvailable(AInfo) then
  begin
    Result := 'Update ' + AInfo.Available + cTexts[TLinesText.Ready].Text;
  end
  else
  begin
    Result := 'Atlas ' + AInfo.Installed;
  end;
end;

class function TAtlasStatusLines.VersionDetail(const AInfo: TAtlasVersionInfo): string;
begin
  if UpdateAvailable(AInfo) and (AInfo.Install <> '') then
  begin
    Result := AInfo.Install;
  end
  else if UpdateAvailable(AInfo) then
  begin
    Result := cTexts[TLinesText.Installed].Text + AInfo.Installed;
  end
  else if not AInfo.CheckEnabled then
  begin
    Result := cTexts[TLinesText.UpdateCheckOff2].Text;
  end
  else if AInfo.Failure <> '' then
  begin
    Result := cTexts[TLinesText.CheckFailed2].Fmt([AInfo.Failure]);
  end
  else if AInfo.Checked then
  begin
    Result := cTexts[TLinesText.UpToDate2].Text;
  end
  else
  begin
    Result := cTexts[TLinesText.NotCheckedYet2].Text;
  end;
end;

class function TAtlasStatusLines.FileText(const AInfo: TAtlasFileInfo): string;
begin
  if AInfo.Name = '' then
  begin
    Exit(cTexts[TLinesText.FileNoneActive].Text);
  end;
  if not AInfo.Known then
  begin
    Result := cTexts[TLinesText.FileNotSavedYet].Fmt([AInfo.Name]);
  end
  else
  begin
    Result := cTexts[TLinesText.FileText].Fmt([AInfo.Name, AInfo.Format.Text]);
  end;
  if AInfo.HasTarget then
  begin
    Result := Result + cTexts[TLinesText.OnSave].Fmt([AInfo.Target.Text]);
  end;
end;

class function TAtlasStatusLines.FileState(const AInfo: TAtlasFileInfo): TAtlasStatusState;
begin
  if (AInfo.Name = '') or not AInfo.Known then
  begin
    Result := TAtlasStatusState.Neutral;
  end
  else if AInfo.Format.LineBreak = TAtlasLineBreak.Mixed then
  begin
    Result := TAtlasStatusState.Yellow;
  end
  else
  begin
    Result := TAtlasStatusState.Green;
  end;
end;

class function TAtlasStatusLines.UnitsOf(const AStatusJson: string): Integer;
var
  mValue: TJSONValue;
begin
  Result := -1;
  mValue := TJSONObject.ParseJSONValue(AStatusJson);
  try
    if mValue is TJSONObject then
    begin
      Result := TJSONObject(mValue).GetValue<Integer>('units', -1);
    end;
  finally
    mValue.Free;
  end;
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.Plugin.Status.Lines', cTexts);

end.
