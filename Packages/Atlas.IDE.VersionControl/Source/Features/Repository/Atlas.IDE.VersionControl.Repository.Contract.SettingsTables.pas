/// <summary>Vertrag zu den Regeln der Tabellen „Projekte“ (vcs.projects) und „Server“ der Seite
/// Versionsverwaltung.</summary>
/// <remarks>Rechnet nur mit übergebenen Werten; Steuerelemente und Texte bleiben bei der Seite.</remarks>
unit Atlas.IDE.VersionControl.Repository.Contract.SettingsTables;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Projects.Contract.VersionControl,
  Atlas.VersionControl.Repository.Contract;

type
  /// <summary>Zeile der Tabelle „Server“: Projekt (Anzeige), Ordner und letzter Zustand.</summary>
  TAtlasVcsServerRow = record
    /// <summary>Anzeigename: Datei- bzw. Ordnername ohne Pfad.</summary>
    Name: string;
    /// <summary>Ordner, der geprüft wird.</summary>
    Folder: string;
    /// <summary>Letztes Ergebnis aus dieser Sitzung.</summary>
    Check: TAtlasVcsServerCheck;
    /// <summary>Läuft gerade eine Prüfung?</summary>
    Checking: Boolean;
  end;

  /// <summary>Woraus die Zeilen der Tabelle „Server“ entstehen.</summary>
  TAtlasVcsServerSources = record
    /// <summary>Aktives Projekt; '' ohne.</summary>
    ProjectFile: string;
    /// <summary>Geöffnete .groupproj, wenn das Projekt darin ist; '' ohne.</summary>
    GroupFile: string;
    /// <summary>Zeilen der Tabelle „Projekte“, auch die aus der .atlas.</summary>
    Projects: TArray<TAtlasVcsProjectMapping>;
    /// <summary>Weiterer Ordner aus „prüfen …“ der Willkommensseite; '' ohne.</summary>
    Extra: string;
  end;

  /// <summary>Regeln beider Tabellen.</summary>
  IAtlasVcsSettingsTables = interface
    ['{3C7E15D8-64AF-4B02-9E71-D08B5A2F96C4}']
    /// <summary>Gespeicherter Text von vcs.projects: Zeilen mit Pfad, je Pfad die erste.</summary>
    function ProjectsJson(const AProjects: TArray<TAtlasVcsProjectMapping>): string;
    /// <summary>Taugt ABranch als Hauptbranch? Wie im Server ein Branchname ohne Leerraum; '' = raten.</summary>
    function BranchValid(const ABranch: string): Boolean;
    /// <summary>Vorbelegte Art für „Aktuelles Projekt“: die der erkannten Arbeitskopie AKind, wenn sie zu
    /// AProjectFile ermittelt wurde (ADetectedProject), sonst "auto".</summary>
    function ProviderFor(const AProjectFile, ADetectedProject: string; AKind: TAtlasVcsKind): string;
    /// <summary>Zeilen der Tabelle „Server“, je Ordner eine: aktuelles Projekt, Tabelle „Projekte“, weiterer Ordner.
    /// AState liefert den letzten Zustand eines Ordners (nil = nie geprüft); in AOld laufende Prüfungen laufen
    /// weiter.</summary>
    function ServerRows(const ASources: TAtlasVcsServerSources; const AOld: TArray<TAtlasVcsServerRow>;
      const AState: TFunc<string, TAtlasVcsServerCheck>): TArray<TAtlasVcsServerRow>;
  end;

implementation

end.
