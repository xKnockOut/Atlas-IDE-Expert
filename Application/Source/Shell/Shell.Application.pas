/// <summary>Einstiegspunkt von AtlasServer: LSP-Server, MCP-Server und Läufe ohne Editor.</summary>
/// <remarks>
/// Host-Rolle Shell: Einstiegspunkt der Anwendung. stdout gehört ausschließlich
/// dem LSP-Protokoll; Diagnosemeldungen laufen über das Logging der Komposition.
/// LSP-Server, MCP-Server und Läufe ohne Editor schreiben ihre Statusdatei für
/// AtlasMonitor (#1901, TServerStatusHeartbeat); --clear-cache und --replay nicht.
/// --status-port (#1902) öffnet die Statusseite aller Server neben dem Modus; allein läuft nur die Seite bis Strg+C.
/// </remarks>
unit Shell.Application;

interface

type
  /// <summary>Einstiegspunkt des Servers.</summary>
  TApplicationShell = class
  public
    /// <summary>Komponiert die Features, startet den Server und liefert den Exit-Code.</summary>
    class function Run: Integer; static;
  end;

implementation

uses
  System.SysUtils,
  System.SyncObjs,
  Atlas.Common.Diagnostics.ShutdownLeaks,
  Atlas.Common.Findings.Output,
  Atlas.Common.Index.PublishedMembers,
  Atlas.Common.Diagnostics.ServerActivity,
  Atlas.Common.Diagnostics.StatusFile,
  Core.StatusHeartbeat,
  Atlas.Common.Index.CacheDirectory,
  Framework.Server,
  Core.CommandLine,
  Core.Bootstrap,
  Core.Linter.Output,
  Shell.Composition,
  Shell.Composition.MergeRisks,
  Shell.Composition.StatusPage,
  Shell.Mcp,
  Shell.ReplayServer,
  Shell.Linter;

function RunServer(const AOptions: TCommandLineOptions): Integer;
var
  mComposition: TServerComposition;
begin
  mComposition := TServerComposition.CreateForStdio(AOptions);
  try
    Result := mComposition.Run;
  finally
    mComposition.Free;
  end;
end;

/// <summary>--status-port allein (#1902): nur die Statusseite, bis Strg+C den Prozess beendet.</summary>
function ServeStatusPage: Integer;
var
  mForever: TEvent;
begin
  mForever := TEvent.Create(nil, True, False, '');
  try
    mForever.WaitFor(INFINITE);
  finally
    mForever.Free;
  end;
  Result := TFindingsOutput.cExitClean;
end;

/// <summary>Berichtsmodi, deren Ziel aus --check nur das Projekt nennt (Architektur, Tests, Zusammenführen, Abfrage,
/// Doku, Lecks, Absturzadresse); False, wenn keiner gewählt ist.</summary>
function RunReportMode(const AOptions: TCommandLineOptions; out AResult: Integer): Boolean;
begin
  Result := True;
  // Vor --check: Das Ziel aus --check ist hier nur das Projekt des Berichts.
  if AOptions.ArchitectureFile <> '' then
  begin
    AResult := TLinterShell.Architecture(AOptions);
  end
  // Vor --check: Das Ziel aus --check ist hier das Testprojekt (#1353).
  else if AOptions.AffectedTests then
  begin
    AResult := TLinterShell.AffectedTests(AOptions);
  end
  // Fehler erst nach dem Zusammenführen (#3637): das Ziel aus --check ist hier das Projekt des Index.
  else if AOptions.MergeRisks then
  begin
    AResult := TShellMergeRisks.CommandLine(AOptions);
  end
  // Code-Abfrage (#1351): das Ziel aus --check ist hier nur das Projekt der Abfrage.
  else if AOptions.QueryText <> '' then
  begin
    AResult := TLinterShell.Query(AOptions);
  end
  // Doku-Abdeckung (#2428): eigenes Ziel.
  else if AOptions.DocCoverageTarget <> '' then
  begin
    AResult := TLinterShell.DocCoverage(AOptions);
  end
  // Leck-Rückspiel (#3840): das Ziel aus --check ist hier das Projekt der Stellen.
  else if AOptions.LeakGapsFile <> '' then
  begin
    AResult := TLinterShell.LeakGaps(AOptions);
  end
  // Regellücken (#3933): das Ziel aus --check ist hier das Projekt des Baus.
  else if AOptions.RuleGapsFile <> '' then
  begin
    AResult := TLinterShell.RuleGaps(AOptions);
  end
  // Korpuslauf (#3857): nur die Korpusliste.
  else if AOptions.RunCorpusFile <> '' then
  begin
    AResult := TLinterShell.RunCorpus(AOptions);
  end
  // Absturzadresse (#3856): nur Map und Meldung.
  else if AOptions.ResolveAddress <> '' then
  begin
    AResult := TLinterShell.ResolveAddress(AOptions);
  end
  // Testabdeckung (#4054): nur der Ausgabeordner von Measure-Coverage.sh.
  else if AOptions.CoverageFolder <> '' then
  begin
    AResult := TLinterShell.TestCoverage(AOptions);
  end
  // Teilmessung der Testabdeckung (#4052): Bereich aus --area.
  else if AOptions.MeasureCoverage then
  begin
    AResult := TLinterShell.MeasureCoverage(AOptions);
  end
  else
  begin
    Result := False;
    AResult := 0;
  end;
end;

/// <summary>Modi mit eigenem Ziel (Berichte, Prüfung, MCP) und sonst der Server über stdio; ClearCache und Replay
/// entscheidet RunMode vorher.</summary>
function RunTargetMode(const AOptions: TCommandLineOptions): Integer;
begin
  if RunReportMode(AOptions, Result) then
  begin
    Exit;
  end;
  // Stückliste (#3613): eigenes Ziel.
  if AOptions.SbomTarget <> '' then
  begin
    Result := TLinterShell.Sbom(AOptions);
  end
  // Im Hintergrund bauen (#2303): eigenes Ziel.
  else if AOptions.BuildTarget <> '' then
  begin
    Result := TLinterShell.Build(AOptions);
  end
  // Doku-Server (#2429): läuft bis Strg+C.
  else if AOptions.DocServeTarget <> '' then
  begin
    Result := TLinterShell.DocServe(AOptions);
  end
  else if AOptions.HotspotsFile <> '' then
  begin
    Result := TLinterShell.Hotspots(AOptions);
  end
  // SCIP-Export (#3959): Ziel aus --check, sonst der aktuelle Ordner.
  else if AOptions.ExportScipFile <> '' then
  begin
    Result := TLinterShell.ExportScip(AOptions);
  end
  // Mutanten (#1460): das Ziel aus --check ist hier nur das Projekt der Symbole.
  else if AOptions.MutateFile <> '' then
  begin
    Result := TLinterShell.Mutate(AOptions);
  end
  // CI-Prüfungen lokal (#3854): ohne Ziel, im Repository des aktuellen Ordners.
  else if AOptions.CheckCi then
  begin
    Result := TLinterShell.CheckCi(AOptions);
  end
  // Anweisungsdateien (#2615): das Ziel aus --check ist hier nur der Ordner der atlas.json.
  else if AOptions.WriteInstructions or AOptions.CheckInstructions then
  begin
    Result := TLinterShell.Instructions(AOptions);
  end
  else if AOptions.CheckTarget <> '' then
  begin
    Result := TLinterShell.Run(AOptions);
  end
  else if AOptions.Mcp then
  begin
    Result := TMcpShell.Run(AOptions);
  end
  // Statusseite (#1902) ohne anderen Modus: Rechner ohne Bildschirm, kein Sprachserver über stdio.
  else if AOptions.StatusPortText <> '' then
  begin
    Result := ServeStatusPage;
  end
  else
  begin
    Result := RunServer(AOptions);
  end;
end;

// Führt den Modus aus AOptions aus; ohne Modus läuft der Server über stdio.
function RunMode(const AOptions: TCommandLineOptions): Integer;
begin
  if AOptions.ClearCache then
  begin
    Result := TLinterShell.ClearCache;
  end
  // Absturzfall nachstellen (#1355): eigener Server im Prozess, Ergebnis auf stderr.
  else if AOptions.ReplayFile <> '' then
  begin
    Result := TShellReplayServer.Main(AOptions.ReplayFile);
  end
  else
  begin
    Result := RunTargetMode(AOptions);
  end;
end;

/// <summary>Statusdatei des Prozesses (#1901) mit Art, Befehl und Ziel; nil für --clear-cache und --replay.
/// </summary>
function StartHeartbeat(const AOptions: TCommandLineOptions): TServerStatusHeartbeat;
var
  mKind: string;
begin
  Result := nil;
  if AOptions.ClearCache or (AOptions.ReplayFile <> '') then
  begin
    Exit;
  end;
  mKind := TServerStatusEntry.cKindLsp;
  if AOptions.RunCommand <> '' then
  begin
    mKind := TServerStatusEntry.cKindCli;
  end
  else if AOptions.Mcp then
  begin
    mKind := TServerStatusEntry.cKindMcp;
  end;
  // Das Ziel des MCP-Servers setzt TMcpShell (Ordner aus --root bzw. dem Arbeitsordner).
  TServerActivity.Shared.Describe(mKind, AOptions.RunCommand, AOptions.RunTarget);
  if AOptions.LogFile <> '' then
  begin
    TServerActivity.Shared.SetLogFile(ExpandFileName(AOptions.LogFile));
  end;
  Result := TServerStatusHeartbeat.Create(TIndexCacheDirectory.DefaultRoot, TServerPlatform.CurrentProcessId,
    TServerActivity.Shared, TServerStatusHeartbeat.cIntervalMs);
end;

/// <summary>Statusseite des Prozesses (#1902): legt sie an (der Sprachserver schaltet sie später aus seinem Thread über
/// server.statusPort) und öffnet sie bei --status-port; False bei ungültigem oder belegtem Port (Meldung auf stderr).
/// </summary>
function StartStatusPage(const AOptions: TCommandLineOptions): Boolean;
begin
  Result := TShellStatusPage.Shared.StartPinned(AOptions.StatusPortText,
    procedure(const AText: string)
    begin
      TLinterOutput.Error(AText);
    end);
end;

{ TApplicationShell }

class function TApplicationShell.Run: Integer;
var
  mOptions: TCommandLineOptions;
  mHeartbeat: TServerStatusHeartbeat;
begin
  try
    mOptions := TCommandLineOptions.FromProcess;
    TShutdownLeaks.SetLogFile(mOptions.LogFile);
    // Vor jedem Modus: Auch Kommandozeile und MCP schreiben Quelltexte (--fix, --format-write, Werkzeuge) und müssen
    // Rechte, Schreibschutz und Hardlinks achten. Vor StartHeartbeat, weil dessen Thread schon Dateien schreibt.
    TServerPlatform.InstallGuards;
    // Sprache der Texte (#1458) für alle Modi: --locale, sonst language aus settings.json, sonst Englisch. Der
    // LSP-Server wählt nach initialize mit der Sprache des Clients neu.
    TCoreBootstrap.UseTextLanguage(mOptions.Locale);
    // Liste der published-Mitglieder je Klasse merken (Hover auf VCL-Klassen kostet sonst jedes Mal rund 1 s).
    TPublishedMembers.UseCache(True);
    mHeartbeat := StartHeartbeat(mOptions);
    try
      Result := TFindingsOutput.cExitFailure;
      if StartStatusPage(mOptions) then
      begin
        Result := RunMode(mOptions);
      end;
    finally
      TShellStatusPage.ReleaseShared;
      mHeartbeat.Free;
    end;
  except
    // Letzte Auffangstelle, falls schon der Aufbau scheitert und kein Logger existiert.
    on E: Exception do
    begin
      TDebugOutput.Write(Format('Unbehandelte Exception %s: %s', [E.ClassName, E.Message]));
      Result := 1;
    end;
  end;
end;

end.
