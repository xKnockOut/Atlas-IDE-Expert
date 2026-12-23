/// <summary>Dienste von Base für die Steuerung des Trackers; ein leeres Feld heißt „nicht verfügbar“.</summary>
/// <remarks>
/// Dienste von Base, die die Steuerung des Trackers braucht. Die Shell füllt sie beim Anmelden
/// (TAtlasTrackerViews.Use) und leert sie beim Abmelden; ein leeres Feld heißt „nicht verfügbar“.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.Services;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.AiText,
  Atlas.IDE.Base.Foundation.BuildRequests,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.VersionControl,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Development,
  Atlas.IDE.Tracker.Issues.Contract.IssueForms,
  Atlas.IDE.Tracker.Issues.Contract.Versions;

type
  /// <summary>Anfrage AMethod mit den Parametern AParamsJson im Hintergrund an den laufenden Server, abbrechbar über
  /// ACancelled (aus jedem Thread). ADone im Hauptthread mit der Antwort als JSON, '' bei Fehler, Abbruch oder nach
  /// ATimeoutMs. False = nicht gestellt (kein Server).</summary>
  TAtlasTrackerRequest = reference to function(const AMethod, AParamsJson: string; ATimeoutMs: Cardinal;
    const ACancelled: TFunc<Boolean>; const ADone: TProc<string>): Boolean;

  TAtlasTrackerServices = record
    /// <summary>Bereiter KI-Anbieter für Texte (#2462); nil ohne.</summary>
    AiText: TFunc<IAtlasAiText>;
    /// <summary>Dateien der Projektgruppe (Units für Links aus der Zusammenfassung).</summary>
    GroupFiles: TFunc<TArray<string>>;
    /// <summary>Projekte der Projektgruppe mit ihren Dateien (Reiter „Entwicklung“, #1269).</summary>
    GroupProjects: TFunc<TArray<TAtlasIssueProject>>;
    /// <summary>Versionsverwaltung (#1891): Dienst bzw. Dialoge des Moduls, ohne Modul die Null-Fassung von Base.
    /// Aufruf aus jedem Thread.</summary>
    Vcs: TFunc<IAtlasVcsService>;
    VcsDialogs: TFunc<IAtlasVcsDialogs>;
    /// <summary>Version des aktiven Projekts in der aktiven Konfiguration und Plattform (#1278, Platzhalter
    /// {version}); '' ohne Projekt oder Versionsinformationen. Hauptthread.</summary>
    ProjectVersion: TFunc<string>;
    /// <summary>Builds des Moduls Build-Pipeline für „Prüfen“ (#2126); die Funktion liefert nil, solange es fehlt
    /// oder nicht läuft.</summary>
    BuildRequests: TFunc<IAtlasBuildRequests>;
    /// <summary>Gibt es den Befehl in der Palette (etwa vom Modul Tests)?</summary>
    HasCommand: TFunc<string, Boolean>;
    /// <summary>Befehl der Palette ausführen.</summary>
    ExecuteCommand: TProc<string>;
    /// <summary>Anfrage an den Server (#2053, Prüfung beim Beenden); antwortet nur, solange das Modul angemeldet ist.
    /// </summary>
    ServerRequest: TAtlasTrackerRequest;
    /// <summary>Aktives Projekt der IDE; '' ohne.</summary>
    ActiveProjectFile: TFunc<string>;
    /// <summary>Dateien mit ungespeicherten Änderungen im Editor.</summary>
    UnsavedFiles: TFunc<TArray<string>>;
    /// <summary>tracker.templateFields aus der .atlas des Projekts (#2137) als Feld-Id → Platzhalter; leer ohne.
    /// </summary>
    TeamTemplateFields: TFunc<string, TAtlasIssueFormMappings>;
    /// <summary>Registry von Base (Beiträge anderer Module wie Debugger und Willkommensseite); nil ohne.</summary>
    Registry: TFunc<IAtlasModuleRegistry>;
    /// <summary>Tracker aus der .atlas eines Projekts (#1261: Anbieter, Adresse, Projekt); leer ohne.</summary>
    TeamTracker: TFunc<string, TAtlasTrackerTarget>;
    /// <summary>Projektdatei, wie die IDE sie führt (.dpr bzw. .dpk mit .dproj daneben → .dproj).</summary>
    ProjectFileOf: TFunc<string, string>;
    /// <summary>Sammelbefehl zum Verschieben offener Issues einer Version; leere Felder: nicht verfügbar.</summary>
    VersionBlocks: TAtlasTrackerVersionBlocks;
  end;

implementation

end.
