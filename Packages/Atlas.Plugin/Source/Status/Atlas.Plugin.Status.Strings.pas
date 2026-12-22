/// <summary>Oberflächentexte des Features Statusfenster auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Features Statusfenster auf Deutsch und Englisch. Die Sprache bestimmt
/// `TAtlasStrings.Language`; jeder Aufruf liest sie neu. Eigene Unit, damit ein neuer Text des Features nicht
/// `Atlas.Plugin.Localization.Strings` ändert, die fast der ganze Kern verwendet; dort bleiben gemeinsame Texte.
/// </remarks>
unit Atlas.Plugin.Status.Strings;

interface

uses
  Atlas.Plugin.Status.Server;

{$SCOPEDENUMS ON}

type
  TAtlasStatusTextId = (
    ServerWindowCaption, ServerWindowNoServer, ServerWindowWaiting, ServerWindowOldServer, ServerWindowHeader,
    ServerStateUnknown, ServerStateLoading, ServerStateReady, ServerStateChecking, ServerWindowQueue,
    ServerWindowCacheHits, ServerWindowUnknownValue, ServerMemorySymbols, ServerMemoryUsages, ServerMemoryLibrary,
    ServerMemoryTrees, ServerMemoryDocuments, ServerMemoryPackages, ServerMemoryRest, ServerMemoryTotal,
    ServerWindowBudget, ServerWindowNoBudget, ServerWindowOverBudget, ServerWindowCheckRun,
    ServerWindowCheckRunning, ServerWindowNoCheckRun, ServerColumnUnit, ServerColumnMs, ServerColumnRule,
    ServerColumnCalls, ServerColumnRequest, ServerColumnCount, ServerColumnAverage, ServerColumnMax,
    ServerColumnFailed, ServerWindowRefresh, ServerWindowRebuild, ServerWindowPackage, ServerWindowUpdated,
    ServerWindowHint, ServerTabServer, ServerTabAssistants, AssistantsNone, AssistantsSession, AssistantsProject,
    AssistantsNotCounting, AssistantsConspicuous, AssistantsUnknown, AssistantsCell, AssistantsNoValue,
    AssistantsDecimal, AssistantsColumnAssistant, AssistantsColumnName, AssistantsColumnCalls, AssistantsColumnErrors,
    AssistantsColumnMedian, AssistantsColumnLongest, AssistantsColumnResponse, AssistantsColumnLargest,
    AssistantsColumnLastFailed, AssistantsSelect, AssistantsLastFailed, AssistantsNoFailure, ServerFindingsCache,
    ServerCheckedNew, ServerCheckedChanged, ServerCheckedUsedUnit, ServerCheckedSuppressions,
    ServerCheckedProjectFindings);

  TAtlasStatusStrings = class
  public
    /// <summary>Text AId in der aktuellen Sprache.</summary>
    class function Text(AId: TAtlasStatusTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasStatusTextId; const AArgs: array of const): string; static;
    /// <summary>Zeile zum Befund-Cache ACache: übernommene, teilweise und ganz geprüfte Dateien, dahinter die Gründe,
    /// die vorkamen; '' ohne Befund-Cache.</summary>
    class function FindingsCache(const ACache: TAtlasServerFindingsCache): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasStatusTextId] of string = (
    ('Atlas-Server',
     'Der Atlas-Server läuft nicht.',
     'Warte auf den Status des Servers …',
     'Dieser Server liefert noch keine Diagnose; gezeigt werden Units, Speicher und Anfragen.',
     'Prozess %d · Version %s · läuft seit %s · %s · Neustarts in dieser Sitzung: %d',
     'unbekannt',
     'lädt',
     'bereit',
     'prüft',
     'Warteschlange: Index %d wartend, %d läuft · Prüfung %d wartend, %d läuft · älteste Wartezeit %s',
     'Cache-Treffer: Index %s · Syntaxbäume %s · %d Units im Index',
     '–',
     'Symbole',
     'Verwendungen',
     'Bibliotheks-Units',
     'Syntaxbäume',
     'Offene Dokumente',
     'Packages (.dcp)',
     'Rest',
     'Prozess gesamt',
     'Budget %s',
     'ohne Budget',
     'Budget überschritten: Verwendungen werden ausgelagert.',
     'Letzter Prüflauf %s: %d Units in %s',
     'Prüflauf läuft: %d Units bisher',
     'Noch kein Prüflauf in dieser Sitzung.',
     'Langsamste Units',
     'ms',
     'Langsamste Regeln',
     'Aufrufe',
     'Langsamste Anfragen',
     'Anzahl',
     'Mittel ms',
     'Maximum ms',
     'Fehler',
     'Aktualisieren',
     'Index neu aufbauen',
     'Diagnosepaket erstellen …',
     'Stand %s',
     'Doppelklick auf eine Unit öffnet sie, auf eine Regel ihre Einstellungen.',
     'Server',
     'KI-Assistenten',
     'Kein KI-Assistent verbunden. Sobald ein KI-Assistent die Atlas-Werkzeuge über MCP nutzt, erscheinen hier ' +
       'seine Aufrufe.',
     'KI-Assistent „%s“ (Prozess %d) · Sitzung seit %s · %d Aufrufe, %d Fehler',
     ' · Projekt %s',
     'KI-Assistent (Prozess %d): zählt keine Aufrufe (mcp.statistics aus oder älterer Server)',
     'Auffällige Fehlerquote (über %d %%, rot): %d',
     'unbekannt',
     '%s (%d)',
     '–',
     ',',
     'KI-Assistent',
     'Name',
     'Aufrufe',
     'Fehler',
     'Median',
     'Längste',
     'Antwort (Median)',
     'Größte',
     'Letzter fehlgeschlagener Aufruf',
     'Eine Zeile wählen, um den letzten fehlgeschlagenen Aufruf ganz zu sehen.',
     '%s · letzter fehlgeschlagener Aufruf: %s',
     '%s: noch kein fehlgeschlagener Aufruf.',
     'Befund-Cache: %d Dateien übernommen · %d nur mit projektweiten Regeln geprüft · %d ganz geprüft',
     'neu %d',
     'geändert %d',
     'verwendete Unit geändert %d',
     'mit Unterdrückungen %d',
     'projektweite Befunde anders %d'),
    ('Atlas server',
     'The Atlas server is not running.',
     'Waiting for the server status …',
     'This server does not report diagnostics yet; showing units, memory and requests.',
     'Process %d · version %s · up %s · %s · restarts this session: %d',
     'unknown',
     'loading',
     'ready',
     'checking',
     'Queue: index %d waiting, %d running · check %d waiting, %d running · oldest wait %s',
     'Cache hits: index %s · syntax trees %s · %d units in the index',
     '–',
     'Symbols',
     'Usages',
     'Library units',
     'Syntax trees',
     'Open documents',
     'Packages (.dcp)',
     'Other',
     'Process total',
     'Budget %s',
     'no budget',
     'Budget exceeded: usages are being offloaded.',
     'Last check run %s: %d units in %s',
     'Check run in progress: %d units so far',
     'No check run in this session yet.',
     'Slowest units',
     'ms',
     'Slowest rules',
     'Calls',
     'Slowest requests',
     'Count',
     'Average ms',
     'Maximum ms',
     'Failed',
     'Refresh',
     'Rebuild index',
     'Create diagnostic package …',
     'As of %s',
     'Double-click a unit to open it, a rule to open its settings.',
     'Server',
     'AI assistants',
     'No AI assistant connected. As soon as an AI assistant uses the Atlas tools via MCP, its calls appear here.',
     'AI assistant "%s" (process %d) · session since %s · %d calls, %d errors',
     ' · project %s',
     'AI assistant (process %d): does not count calls (mcp.statistics off or older server)',
     'Conspicuous error rate (over %d %%, red): %d',
     'unknown',
     '%s (%d)',
     '–',
     '.',
     'AI assistant',
     'Name',
     'Calls',
     'Errors',
     'Median',
     'Longest',
     'Response (median)',
     'Largest',
     'Last failed call',
     'Select a row to see the full last failed call.',
     '%s · last failed call: %s',
     '%s: no failed call yet.',
     'Findings cache: %d files taken over · %d checked only with project-wide rules · %d checked completely',
     'new %d',
     'changed %d',
     'used unit changed %d',
     'with suppressions %d',
     'project-wide findings differ %d'));

{ TAtlasStatusStrings }

class function TAtlasStatusStrings.Text(AId: TAtlasStatusTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasStatusStrings.Fmt(AId: TAtlasStatusTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

class function TAtlasStatusStrings.FindingsCache(const ACache: TAtlasServerFindingsCache): string;
const
  cReasonIds: array[TAtlasServerCheckReason] of TAtlasStatusTextId = (TAtlasStatusTextId.ServerCheckedNew,
    TAtlasStatusTextId.ServerCheckedChanged, TAtlasStatusTextId.ServerCheckedUsedUnit,
    TAtlasStatusTextId.ServerCheckedSuppressions, TAtlasStatusTextId.ServerCheckedProjectFindings);
var
  mReason: TAtlasServerCheckReason;
  mReasons: TArray<string>;
  mCount: Integer;
begin
  Result := '';
  if not ACache.Known then
  begin
    Exit;
  end;
  mCount := 0;
  SetLength(mReasons, Length(ACache.Reasons));
  for mReason := Low(TAtlasServerCheckReason) to High(TAtlasServerCheckReason) do
  begin
    if ACache.Reasons[mReason] > 0 then
    begin
      mReasons[mCount] := Fmt(cReasonIds[mReason], [ACache.Reasons[mReason]]);
      Inc(mCount);
    end;
  end;
  SetLength(mReasons, mCount);
  Result := Fmt(TAtlasStatusTextId.ServerFindingsCache, [ACache.Reused, ACache.ProjectRules, ACache.Checked]);
  if mCount > 0 then
  begin
    Result := Result + ' (' + string.Join(', ', mReasons) + ')';
  end;
end;

end.
