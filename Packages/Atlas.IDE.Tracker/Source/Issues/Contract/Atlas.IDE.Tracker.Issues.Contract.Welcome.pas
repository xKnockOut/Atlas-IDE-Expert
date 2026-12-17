/// <summary>Verbindung des Trackers zur Willkommensseite und zu den Projekt-Zusammenfassungen von Base.</summary>
/// <remarks>
/// Verbindung des Trackers zur Willkommensseite und zu den Projekt-Zusammenfassungen von Base (#1455, #3093):
/// Projekte des Bereichs „Projekte“, gewähltes Projekt, Öffnen, geänderte Kacheln sowie Lesen und Schreiben
/// der Zusammenfassung eines Projekts. Umgesetzt in der Shell (Atlas.IDE.Tracker.Shell.WelcomeLink); der Root
/// sieht nur diesen Vertrag. Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.Welcome;

interface

uses
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.IDE.Base.Foundation.WelcomeTiles;

type
  /// <summary>Änderung an der Zusammenfassung eines Projekts (UpdateSummary).</summary>
  TAtlasTrackerSummaryChange = reference to procedure(var ASummary: TAtlasProjectSummary);

  IAtlasTrackerWelcome = interface
    ['{5B8E2C47-1D93-4F6A-A0B5-7C3E9D21F684}']
    /// <summary>Projekte des Bereichs „Projekte“ in dessen Reihenfolge; leer ohne Willkommensseite.</summary>
    function Projects: TArray<TAtlasWelcomeProject>;
    /// <summary>Dort gewähltes Projekt; '' ohne.</summary>
    function Selected: string;
    /// <summary>Anzeigename von AProject aus der Liste, sonst der Dateiname ohne Endung; '' ohne Projekt.</summary>
    function NameOf(const AProject: string): string;
    /// <summary>AProject öffnen: über die Willkommensseite, ohne sie direkt in der IDE.</summary>
    procedure Open(const AProject: string);
    /// <summary>Stand der Versionsverwaltung von AProject neu abfragen (nach „Beginnen“).</summary>
    procedure Refresh(const AProject: string);
    /// <summary>Branch und Art der Versionsverwaltung von AProject aus der Zusammenfassung dieser Sitzung.
    /// </summary>
    function VcsOf(const AProject: string): TAtlasProjectVcs;
    /// <summary>Gespeicherte Zusammenfassung von AProject; False ohne.</summary>
    function LoadSummary(const AProject: string; out ASummary: TAtlasProjectSummary): Boolean;
    /// <summary>Zusammenfassung von AProject lesen, mit AChange ändern und speichern.</summary>
    procedure UpdateSummary(const AProject: string; const AChange: TAtlasTrackerSummaryChange);
    /// <summary>Inhalt der Kachel AId geändert.</summary>
    procedure TileChanged(const AId: string);
    /// <summary>Titel oder Schalter der Kachel AId geändert.</summary>
    procedure TileInfoChanged(const AId: string);
  end;

implementation

end.
