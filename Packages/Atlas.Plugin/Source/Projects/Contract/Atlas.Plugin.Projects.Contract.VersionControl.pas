/// <summary>Zeile der Tabelle „Projekte“ der Seite Versionsverwaltung: „Gilt für“, Art und Hauptbranch eines
/// Projekts.</summary>
/// <remarks>
/// Zeile der Tabelle „Projekte“ der Seite Versionsverwaltung (#1286): „Gilt für“, Art und Hauptbranch eines
/// Projekts. Nur Daten, damit der Vertrag zwischen Modulen (Atlas.IDE.Base.Foundation.VersionControl) sie
/// nennen kann; Lesen, Schreiben und Auflösen in Atlas.Plugin.Projects.VersionControl (TAtlasVcsProjects).
/// </remarks>
unit Atlas.Plugin.Projects.Contract.VersionControl;

interface

type
  TAtlasVcsProjectMapping = record
    /// <summary>Pfad einer .dproj, einer .groupproj oder eines Ordners, wie eingegeben.</summary>
    Match: string;
    /// <summary>"auto", "git", "svn" oder "off".</summary>
    Provider: string;
    /// <summary>Hauptbranch; '' = raten.</summary>
    MainBranch: string;
    /// <summary>Zeile aus dem Abschnitt vcs der .atlas (schreibgeschützt).</summary>
    Team: Boolean;
  end;

implementation

end.
