/// <summary>Daten der Prüfung vor dem Kompilieren, die Logik und Hosting teilen: Units, Treffer und Ergebnis.</summary>
/// <remarks>
/// Daten der Prüfung vor dem Kompilieren (#529), die Logik (Atlas.IDE.BuildPipeline.Pipeline.Internals.Gate) und
/// Hosting (Atlas.IDE.BuildPipeline.Pipeline.Hosting.Gate) teilen: Units mit ihrem Stand, Treffer, fehlende
/// Begleitänderungen (#3921) und Ergebnis.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Contract.Gate;

interface

uses
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.Contract.Steps,
  Atlas.Plugin.Build.Contract.Gate;

type
{$SCOPEDENUMS ON}
  /// <summary>Ergebnis der Prüfung vor dem Compile.</summary>
  TAtlasGateOutcome = (Passed, Reported, Blocked, Overridden, TimedOut);
{$SCOPEDENUMS OFF}

  /// <summary>Unit des Projekts mit ihrem Stand, wie die IDE sie kennt.</summary>
  TAtlasGateUnit = record
    FileName: string;
    /// <summary>Stand der Unit: Prüfsumme des ungespeicherten Puffers bzw. Zeitstempel der Datei; gleicher Text,
    /// gleicher Stand.</summary>
    Stamp: string;
    /// <summary>Änderungszeit (Datei bzw. jetzt bei ungespeichertem Puffer); 0 = unbekannt.</summary>
    ModifiedAt: TDateTime;
  end;

  TAtlasGateUnits = TArray<TAtlasGateUnit>;

  /// <summary>Treffer der Prüfung mit Datei.</summary>
  TAtlasGateFinding = record
    FileName: string;
    Problem: TAtlasProblem;
  end;

  TAtlasGateFindings = TArray<TAtlasGateFinding>;

  /// <summary>Antwort auf die Frage nach fehlenden Begleitänderungen (coChange, #3921).</summary>
  TAtlasGateCoChangeAnswer = record
    /// <summary>Befunde an den geänderten Dateien; der Schweregrad kommt aus der atlas.json.</summary>
    Findings: TAtlasGateFindings;
    /// <summary>Das Projekt hat Regeln (coChange) und co-change-missing ist an (#4320).</summary>
    HasRules: Boolean;
    /// <summary>Warum nichts geprüft wurde (z. B. keine Arbeitskopie); '' wenn geprüft.</summary>
    Note: string;
    /// <summary>Der Server hat nicht oder nicht rechtzeitig geantwortet; dann ohne Befunde.</summary>
    Unanswered: Boolean;
  end;

  /// <summary>Was die Prüfung der Begleitänderungen außer den Fehlern ergeben hat (#3921).</summary>
  TAtlasGateCoChangeInfo = record
    /// <summary>Fehlende Begleitänderungen, die nur gemeldet werden.</summary>
    Open: Integer;
    /// <summary>Nicht geprüft: keine Antwort, keine Zeit mehr oder keine Arbeitskopie. Ohne Antwort und ohne Zeit nur
    /// bei einem Projekt, das in dieser Sitzung schon mit Regeln geantwortet hat (#4320).</summary>
    Skipped: Boolean;
  end;

  /// <summary>Was die Prüfung eines Laufs ergeben hat, für die Schrittübersicht (#2302). Ran = False: keine Unit
  /// geändert und kein Fehler unter den Begleitänderungen; CoChange gilt auch dann.</summary>
  TAtlasGateRunInfo = record
    Ran: Boolean;
    Outcome: TAtlasGateOutcome;
    Findings: TAtlasGateFindings;
    CheckedUnits: Integer;
    /// <summary>Begleitänderungen (#3921); die mit Schweregrad Fehler stehen in Findings.</summary>
    CoChange: TAtlasGateCoChangeInfo;
  end;

  /// <summary>Einstellungen der Prüfung vor dem Compile, wie die Shell sie aus den Plugin-Einstellungen liest.
  /// </summary>
  TAtlasGateConfig = record
    /// <summary>build.gateTimeoutMs: Zeitlimit der ganzen Prüfung; der Teilnehmer begrenzt es auf den erlaubten
    /// Bereich.</summary>
    TimeoutMs: Integer;
    /// <summary>Geltende Stufe und woher sie kommt: build.gate oder die Zuordnung nach Branch (#2634).</summary>
    Level: TAtlasGateLevel;
    /// <summary>build.gateOverride (#2639).</summary>
    OverrideOffered: Boolean;
    /// <summary>build.gateCoChange (#3921).</summary>
    CoChange: Boolean;
  end;

  /// <summary>Units eines Projekts zum Zeitpunkt des Compiles; AOutputTime = Änderungszeit der Ausgabedatei, 0 ohne.
  /// False, wenn das Projekt nicht lesbar ist (dann keine Prüfung).</summary>
  TAtlasGateUnitsFunc = reference to function(const AProject: TAtlasCompileProject; out AUnits: TAtlasGateUnits;
    out AOutputTime: TDateTime): Boolean;
  /// <summary>Befunde einer Unit, höchstens ATimeoutMs lang; False = Zeitlimit überschritten oder Server nicht
  /// erreichbar (dann gilt die Unit als nicht geprüft).</summary>
  TAtlasGateCheckFunc = reference to function(const AFileName: string; ATimeoutMs: Integer;
    out AProblems: TArray<TAtlasProblem>): Boolean;

  /// <summary>Meldet das Ergebnis im Meldungsfenster; liefert bei Blocked den Grund für den Abbruch.
  /// ACheckedUnits = Zahl der geprüften Units, ANotifyTimeout = Zeitlimit zum ersten Mal in dieser Sitzung,
  /// ALevel = geltende Stufe und ihre Herkunft (Branch), AAsking = Atlas fragt nach dem Abbruch (#2639), die Meldung
  /// nennt dann nicht das Übergehen binnen 10 s.</summary>
  TAtlasGateReportFunc = reference to function(const AProject: TAtlasCompileProject;
    const AFindings: TAtlasGateFindings; ACheckedUnits: Integer; AOutcome: TAtlasGateOutcome;
    ANotifyTimeout: Boolean; const ALevel: TAtlasGateLevel; AAsking: Boolean): string;
  /// <summary>Einstellungen für AProject: Die Stufe hängt vom Branch seiner Arbeitskopie ab (#2634).</summary>
  TAtlasGateConfigFunc = reference to function(const AProject: TAtlasCompileProject): TAtlasGateConfig;
  /// <summary>Schritt der Prüfung für die Schrittübersicht (#2302): AInfo = Ergebnis des Laufs, ARan = False, wenn
  /// ein Teilnehmer davor abgebrochen hat (dann nur Name und Stufe).</summary>
  TAtlasGateStepFunc = reference to function(const AInfo: TAtlasGateRunInfo; const ALevel: TAtlasGateLevel;
    ARan: Boolean): TAtlasBuildStep;

  /// <summary>Fragt den Server nach fehlenden Begleitänderungen zu AProject, höchstens ATimeoutMs lang; False ohne
  /// Antwort.</summary>
  TAtlasGateCoChangeFunc = reference to function(const AProject: TAtlasCompileProject; ATimeoutMs: Integer;
    out AAnswer: TAtlasGateCoChangeAnswer): Boolean;
  /// <summary>Meldet offene Begleitänderungen bzw. den Grund, warum nichts geprüft wurde.</summary>
  TAtlasGateCoChangeReport = reference to procedure(const AProject: TAtlasCompileProject;
    const AAnswer: TAtlasGateCoChangeAnswer);

  /// <summary>Frage nach fehlenden Begleitänderungen an den laufenden Server.</summary>
  IAtlasCoChangeServer = interface
    ['{80F17CDE-16D1-4BF4-950D-A57107EA5DC3}']
    /// <summary>Fragt nach dem Projekt AProjectFile, höchstens ATimeoutMs lang; AUnsaved sind im Editor geänderte,
    /// nicht gespeicherte Dateien, sie zählen als geändert (#4320). False ohne Sitzung, bei Zeitlimit, Fehler oder
    /// unlesbarer Antwort.</summary>
    function Query(const AProjectFile: string; const AUnsaved: TArray<string>; ATimeoutMs: Integer;
      out AAnswer: TAtlasGateCoChangeAnswer): Boolean;
  end;

implementation

end.
