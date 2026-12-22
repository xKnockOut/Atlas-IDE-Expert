/// <summary>Texte zu eingefügten Leck- und Absturzberichten, auf Deutsch und Englisch (#1455).</summary>
/// <remarks>
/// Texte zu eingefügten Leck- und Absturzberichten, auf Deutsch und Englisch (#1455). Die Sprache bestimmt Base
/// (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.RuntimeReportTexts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasRuntimeReportTextId = (
    RuntimeReportNoProject, RuntimeReportEmpty, RuntimeReportNoServer, RuntimeReportNone, RuntimeReportCrashTitle,
    RuntimeReportLeakTitle, RuntimeReportMapMissing, RuntimeReportMapDiffers, RuntimeReportGroup,
    RuntimeReportCrashedThread, RuntimeReportThread, RuntimeReportMore, RuntimeReportLine, RuntimeReportCrashSite,
    RuntimeReportLeakSite, RuntimeReportMarked, RuntimeReportCleared, RuntimeReportBuildInfo, RuntimeReportBuildDirty,
    RuntimeReportTab, RuntimeReportCreateIssue);

  TAtlasRuntimeReportStrings = class
  public
    /// <summary>Text zu AId in der aktuellen Sprache.</summary>
    class function Text(AId: TAtlasRuntimeReportTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasRuntimeReportTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasRuntimeReportTextId] of string = (
    ('Atlas: Kein Projekt geöffnet; der Bericht braucht das Projekt für Map-Datei und Quelltexte.',
     'Atlas: Die Zwischenablage enthält keinen Text. Bericht kopieren und den Befehl noch einmal wählen.',
     'Atlas: Der Server antwortet nicht; der Bericht wurde nicht ausgewertet.',
     'Atlas: Kein Leck- oder Absturzbericht erkannt (FastMM, ReportMemoryLeaksOnShutdown, madExcept, EurekaLog, ' +
     'JclDebug oder Meldung einer Exception).',
     'Atlas: Absturz (%s): %s',
     'Atlas: Lecks (%s): %s',
     'Atlas: Map-Datei %s fehlt; Zeilen ohne Debug-Informationen bleiben offen (Linker-Option „Map-Datei: ' +
     'Detailliert“).',
     'Atlas: Map-Datei %s gehört nicht zur EXE; Zeilen können falsch sein.',
     '  %s × %d (%d Bytes)',
     '  Thread der Exception: %s',
     '  Thread: %s',
     '  … %d weitere',
     ', Zeile %d',
     '  ← Absturzstelle',
     '  ← Erzeugungsstelle',
     'Atlas: %d Stellen im Editor markiert.',
     'Atlas: Markierungen des Laufzeitberichts entfernt.',
     'Atlas: Stand des letzten Builds (BuildInfo): Commit %s, Branch %s%s, %s, %s %s',
     ' (geändert)',
     'Atlas-Laufzeitbericht',
     '→ Issue anlegen … (Doppelklick)'),
    ('Atlas: No project is open; the report needs the project for the map file and sources.',
     'Atlas: The clipboard holds no text. Copy the report and choose the command again.',
     'Atlas: The server does not answer; the report was not analyzed.',
     'Atlas: No leak or crash report recognized (FastMM, ReportMemoryLeaksOnShutdown, madExcept, EurekaLog, ' +
     'JclDebug or an exception message).',
     'Atlas: Crash (%s): %s',
     'Atlas: Leaks (%s): %s',
     'Atlas: Map file %s is missing; lines without debug information stay open (linker option "Map file: ' +
     'Detailed").',
     'Atlas: Map file %s does not belong to the EXE; lines may be wrong.',
     '  %s × %d (%d bytes)',
     '  Thread of the exception: %s',
     '  Thread: %s',
     '  … %d more',
     ', line %d',
     '  ← crash site',
     '  ← creation site',
     'Atlas: %d locations marked in the editor.',
     'Atlas: Runtime report markers removed.',
     'Atlas: State of the last build (BuildInfo): commit %s, branch %s%s, %s, %s %s',
     ' (changed)',
     'Atlas runtime report',
     '→ Create issue … (double-click)'));

{ TAtlasRuntimeReportStrings }

class function TAtlasRuntimeReportStrings.Text(AId: TAtlasRuntimeReportTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasRuntimeReportStrings.Fmt(AId: TAtlasRuntimeReportTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
