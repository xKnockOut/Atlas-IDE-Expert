unit Atlas.IDE.Tracker.Issues.Contract.Services;

// Dienste von Base, die die Steuerung des Trackers braucht. Die Shell füllt sie beim Anmelden
// (TAtlasTrackerViews.Use) und leert sie beim Abmelden; ein leeres Feld heißt „nicht verfügbar“.

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.AiText,
  Atlas.IDE.Base.Foundation.VersionControl,
  Atlas.IDE.Tracker.Issues.Contract.Development;

type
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
  end;

implementation

end.
