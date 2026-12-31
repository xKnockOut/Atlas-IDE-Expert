/// <summary>Vorschläge für die Ordner einer Projektzuordnung (#1926) als Daten zwischen Steuerung und Dialog, ohne
/// VCL.</summary>
unit Atlas.IDE.Tracker.Issues.Contract.Paths;

interface

uses
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Projects;

type
{$SCOPEDENUMS ON}
  /// <summary>Warum ein Ordner vorgeschlagen wird.</summary>
  TAtlasTrackerPathReason = (Project, External, Submodule, Group, Remote, Worktree);
{$SCOPEDENUMS OFF}

  /// <summary>Ein Fund für die Liste im Dialog.</summary>
  TAtlasTrackerPathSuggestion = record
    /// <summary>Wurzel der Arbeitskopie, ohne „\“ am Ende.</summary>
    Folder: string;
    /// <summary>"git" bzw. "svn".</summary>
    Kind: string;
    Reason: TAtlasTrackerPathReason;
    /// <summary>Was den Fund belegt: Name der .groupproj, Ordner mit svn:externals bzw. die origin-Adresse.
    /// </summary>
    Detail: string;
    /// <summary>Vorbelegung des Hakens: sicher zugehörig (Projekt, External, Submodul, origin) ja, sonst nein.
    /// </summary>
    Checked: Boolean;
  end;

  /// <summary>Arbeitskopie zu einem Ordner; nil ohne. Läuft im Hintergrund.</summary>
  TAtlasTrackerVcsLookup = reference to function(const AFolder: string): IAtlasVersionControl;

  /// <summary>Was „Prüfen“ zu einem Ordner meldet.</summary>
  TAtlasTrackerPathState = record
    /// <summary>Geprüfter Ordner.</summary>
    Folder: string;
    /// <summary>Art der Versionsverwaltung; None = keine Arbeitskopie.</summary>
    Kind: TAtlasVcsKind;
    /// <summary>Branch, ohne Branch die kurze Revision; '' unbekannt.</summary>
    Branch: string;
  end;

  /// <summary>„Prüfen“ und „Vorschlagen …“ für die Ordner einer Projektzuordnung; ohne eigenen Zustand, daher auch im
  /// Hintergrund. Die Versionsverwaltung und die Liste „Wieder öffnen“ bringt der Aufrufer mit.</summary>
  IAtlasTrackerPathSuggestions = interface
    ['{8C1E6F0B-2D54-4B7E-9A43-6E0F7B1D25C9}']
    /// <summary>Gilt AProject (Tracker-Projekt der Zeile) als GitHub "owner/repo"?</summary>
    function IsOwnerRepo(const AProject: string): Boolean;
    /// <summary>Pfad einer .dproj bzw. .groupproj aus einem Wert der Liste „Wieder öffnen“ der IDE; '' ohne.</summary>
    function RecentProjectOf(const AValue: string): string;
    /// <summary>„Prüfen“: Art und Branch der Arbeitskopie AFolder.</summary>
    function Check(const AFolder: string; const AVcs: TAtlasTrackerVcsLookup): TAtlasTrackerPathState;
    /// <summary>„Vorschlagen …“: Funde zur Zeile AMapping an AFound anhängen, ohne die schon hinterlegten Ordner.
    /// ARecent: zuletzt geöffnete Projekte, nur bei "owner/repo" gefragt. Bricht eine unlesbare Datei die Suche ab,
    /// steht in AFound, was bis dahin gefunden wurde.</summary>
    procedure Search(const AMapping: TAtlasTrackerProjectMapping; const ARecent: TArray<string>;
      const AVcs: TAtlasTrackerVcsLookup; var AFound: TArray<TAtlasTrackerPathSuggestion>);
  end;

implementation

end.
