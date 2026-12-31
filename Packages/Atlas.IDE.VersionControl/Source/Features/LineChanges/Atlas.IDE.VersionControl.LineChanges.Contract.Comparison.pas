/// <summary>Vertrag der Änderungsmarken: gewählte Vergleichsbasis, der Stand einer Datei darin und dessen
/// Kennung.</summary>
/// <remarks>
/// Vergleichsbasis der Änderungsmarken (#898): Statt nur mit dem letzten Stand der Arbeitskopie vergleichen die Marken
/// auf Wunsch mit dem neuesten Stand im Repository, einem anderen Branch oder dem Abzweigpunkt vom Hauptbranch, unter
/// Git und SVN gleich (TAtlasVcsBase). Die Wahl gilt je Projektgruppe. Umgesetzt in
/// Atlas.IDE.VersionControl.LineChanges.Providers.Comparison; das Hosting bekommt sie als IAtlasLineComparison. Die
/// kurze Kennung des Stands (Hash bzw. Revision) liefert IAtlasLineRevisions, umgesetzt in
/// Atlas.IDE.VersionControl.LineChanges.Providers.Revisions.</remarks>
unit Atlas.IDE.VersionControl.LineChanges.Contract.Comparison;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Comparison;

type
  /// <summary>Stand einer Datei in der Vergleichsbasis.</summary>
  TAtlasLineStand = record
    /// <summary>Ok: Content gilt. Sonst gibt es keine Marken (nicht versioniert, Fehler).</summary>
    Outcome: TAtlasVcsOutcome;
    /// <summary>Inhalt in der Basis; leer, wenn es die Datei dort noch nicht gab (dann ist alles neu).</summary>
    Content: TBytes;
    /// <summary>Die gewählte Basis gibt es nicht (Branch gelöscht, kein Upstream) oder der Server antwortet nicht:
    /// Verglichen wird mit dem letzten Stand der Arbeitskopie.</summary>
    Fallback: Boolean;
  end;

  /// <summary>Vergleichsbasis der geöffneten Projektgruppe. Read läuft im Hintergrund und startet Prozesse, alles
  /// andere im Hauptthread.</summary>
  IAtlasLineComparison = interface
    ['{5B0C7E64-1D0F-4E0B-9C1B-7A3D51E2B8F4}']
    /// <summary>Gewählte Basis der geöffneten Projektgruppe, ohne eigene Wahl die aus den Einstellungen.</summary>
    function Current: TAtlasVcsBase;
    /// <summary>Merkt ABase für die geöffnete Projektgruppe; ohne Projekt nur bis zum Ende der Sitzung.</summary>
    procedure Choose(const ABase: TAtlasVcsBase);
    /// <summary>Hauptbranch des aktiven Projekts für den Abzweigpunkt; '' heißt raten.</summary>
    function MainBranch: string;
    /// <summary>Stand von AFileName in ABase; AMainBranch wie von MainBranch.</summary>
    function Read(const AVcs: IAtlasVersionControl; const AFileName: string; const ABase: TAtlasVcsBase;
      const AMainBranch: string): TAtlasLineStand;
  end;

  /// <summary>Kennung des Stands einer Vergleichsbasis. Startet Prozesse, nur im Hintergrund.</summary>
  IAtlasLineRevisions = interface
    ['{93E7D0B5-4A1C-4F82-8B36-E5F20C7A9D14}']
    /// <summary>Kurze Kennung des Stands zu ABase ("1a2b3c4", "r42"); '' wenn es ihn nicht gibt oder SVN nur „neuester
    /// Stand“ sagt. Startet Prozesse, nur im Hintergrund aufrufen.</summary>
    function RevisionOf(const AVcs: IAtlasVersionControl; const ABase: TAtlasVcsBase;
      const AMainBranch: string): string;
  end;

implementation

end.
